import { expect, test, type Page } from "@playwright/test";
import { mkdir } from "node:fs/promises";
import { join } from "node:path";

import { waitForLiveConnected } from "./helpers/e2e";

type Entry = { name: string; url: string; schema: string };

const standaloneBase = process.env.PHASE173_STANDALONE_BASE_URL || "http://standalone_ops:4003";
const screenshotDir = process.env.PHASE173_SCREENSHOT_DIR || "test-results/phase173";
const entries: Entry[] = [
  {
    name: "mounted",
    url: "/admin/search/phase173/health",
    schema: "ScrypathEcommerce.Catalog.Product"
  },
  {
    name: "standalone",
    url: `${standaloneBase}/ops/phase173/health`,
    schema: "ScrypathOps.Phase173FixtureSchema"
  }
];

async function visit(page: Page, entry: Entry, scenario = "healthy"): Promise<void> {
  const url = new URL(entry.url, process.env.PLAYWRIGHT_BASE_URL || "http://web:4002");
  url.searchParams.set("scenario", scenario);
  await page.goto(url.toString());
  await waitForLiveConnected(page);
  await expect(page.getByRole("heading", { name: "Search health", exact: true })).toBeVisible();
}

async function chooseScenario(page: Page, scenario: string): Promise<void> {
  await page.getByLabel("Fixture scenario").selectOption(scenario);
  await expect(page.getByLabel("Fixture scenario")).toHaveValue(scenario);
  await waitForLiveConnected(page);
}

// A surface's fill and its three plain borders. The 2px inline-start rule is left out on purpose:
// it is the one part of a verdict that carries the state, so it is compared separately below.
async function surfaceFingerprint(page: Page): Promise<string[]> {
  return page.evaluate(() => {
    const style = (selector: string) => {
      const node = document.querySelector<HTMLElement>(selector);
      if (!node) return "missing";
      const computed = getComputedStyle(node);
      return [
        computed.backgroundColor,
        computed.borderTopColor,
        computed.borderRightColor,
        computed.borderBottomColor
      ].join("|");
    };

    return [
      style(".ops-verdict"),
      style(".ops-schema-signal-card")
    ];
  });
}

async function verdictRuleColor(page: Page): Promise<string> {
  return page
    .locator(".ops-verdict")
    .first()
    .evaluate((node) => getComputedStyle(node).borderInlineStartColor);
}

async function setTheme(page: Page, preference: "light" | "dark"): Promise<void> {
  await page.evaluate(
    ({ key, value }) => window.localStorage.setItem(key, value),
    { key: "phx:theme", value: preference }
  );
  await page.reload();
  await waitForLiveConnected(page);
  await expect(page.locator("html")).toHaveAttribute("data-theme-preference", preference);
  await expect(page.locator("html")).toHaveAttribute("data-theme-effective", preference);
}

test("mounted empty backend history is unverified and a cut is a lower bound", async ({ page }) => {
  const entry = entries[0];
  await visit(page, entry, "empty-history");
  const row = page.getByTestId("posture-row").first();
  await expect(row).toContainText("Meilisearch task history could not be verified. Check access.");
  await expect(row.locator("[data-step='meilisearch'] svg")).toHaveAttribute("data-marker", "hollow");
  await expect(row.locator("[data-sync-status='clear']")).toHaveCount(0);

  await visit(page, entry, "cut-history");
  await expect(row).toContainText("at least 1 failed");
  await expect(row.locator("[data-sync-status='failed']")).toHaveText("Failed");
  await expect(row.getByTestId("posture-failed-sync-link")).toBeVisible();
  await expect(row.locator("[data-sync-status='clear']")).toHaveCount(0);
});

for (const entry of entries) {
  for (const scenario of ["unavailable", "unknown"] as const) {
    test(`${entry.name} preserves the readable sibling when ${scenario} source fails`, async ({ page }) => {
      await visit(page, entry, scenario);
      const row = page.getByTestId("posture-row").first();
      const missing = scenario === "unavailable" ? "meilisearch" : "queue";
      const readable = scenario === "unavailable" ? "queue" : "meilisearch";

      await expect(row.locator(".ops-progress__step")).toHaveCount(3);
      await expect(row.locator(`[data-step='${missing}'] svg`)).toHaveAttribute("data-marker", "hollow");
      await expect(row.locator(`[data-step='${readable}'] svg`)).toHaveAttribute("data-marker", "filled");
      await expect(row).toContainText(
        scenario === "unavailable" ? "Could not connect to the search backend." : "Could not read the Oban queue."
      );
      await expect(row).toContainText("No successful observation recorded.");
      await expect(row.locator("[data-sync-status='clear']")).toHaveCount(0);
    });
  }

  test(`${entry.name} failed work remains keyboard reachable at both sizes and themes`, async ({ page }) => {
    await visit(page, entry, "failed");
    for (const theme of ["light", "dark"] as const) {
      await setTheme(page, theme);
      for (const width of [390, 1280]) {
        await page.setViewportSize({ width, height: 900 });
        const row = page.getByTestId("posture-row").first();
        const link = row.getByTestId("posture-failed-sync-link");
        await expect(row).toContainText("Failed");
        await expect(link).toBeVisible();
        await link.focus();
        await expect(link).toBeFocused();
        expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(width);
      }
    }
    const link = page.getByTestId("posture-failed-sync-link").first();
    const href = await link.getAttribute("href");
    const destination = new URL(href!, page.url());
    expect(destination.pathname).toBe(entry.name === "mounted" ? "/admin/search/failed-sync" : "/ops/failed-sync");
    expect(destination.searchParams.get("schema")).toBe(entry.schema);
    await page.keyboard.press("Enter");
    await expect(page).toHaveURL(new RegExp(`failed-sync\\?schema=${encodeURIComponent(entry.schema)}$`));
    await waitForLiveConnected(page);
    await expect(page.getByRole("heading", { name: "Failed sync work", exact: true })).toBeVisible();
    await expect(page.locator(`#failed-sync-filters input[name='schema[]'][value='${entry.schema}']`)).toBeChecked();
  });

  test(`${entry.name} Search health keeps status local and distinguishes unknown, unused, and empty`, async ({ page }) => {
    test.info().annotations.push({ type: "source-sha", description: process.env.SCRYPATH_SOURCE_SHA || "unknown" });
    await visit(page, entry);

    const baseline = await surfaceFingerprint(page);
    const healthyRule = await verdictRuleColor(page);
    // The verdict says Clear through the shared status component: the word, then a decorative
    // icon, both in the one status color.
    const healthyStatus = page.locator(".ops-verdict [data-sync-status]");
    await expect(healthyStatus).toHaveAttribute("data-sync-status", "clear");
    await expect(healthyStatus.locator(".ops-sync-status__word")).toHaveText("Clear");
    await expect(healthyStatus.locator("svg")).toHaveAttribute("data-shape", "filled");
    const healthyStatusColors = await healthyStatus.evaluate((status) => ({
      word: getComputedStyle(status.querySelector(".ops-sync-status__word")!).color,
      icon: getComputedStyle(status.querySelector("svg")!).color
    }));
    expect(healthyStatusColors.icon).toBe(healthyStatusColors.word);
    const healthyRow = page.getByTestId("posture-row").first();
    await expect(healthyRow.locator(".ops-badge")).toHaveCount(0);
    await expect(page.locator(".ops-metric")).toHaveCount(0);
    // Nothing is waiting, so no step carries a count: the row is its status word and a progress
    // line whose three markers are filled and whose only detail is the last success.
    await expect(healthyRow.locator(".ops-progress__step")).toHaveCount(3);
    await expect(healthyRow.locator(".ops-progress__marker[data-marker='filled']")).toHaveCount(3);
    await expect(healthyRow.locator(".ops-progress__detail")).toHaveCount(1);
    await expect(healthyRow.locator(".ops-progress__label").first()).toHaveCSS("font-size", "12px");
    const detail = healthyRow.locator(".ops-progress__detail");
    await expect(detail).toHaveCSS("font-size", "14px");
    await expect(detail).toHaveCSS("line-height", "21px");
    await expect(detail).toHaveCSS("font-weight", "400");
    await expect(page.getByTestId("posture-row").first()).toContainText(entry.schema);

    await chooseScenario(page, "failed");
    await expect(page.locator(".ops-verdict")).toContainText("Sync jobs and Meilisearch tasks failed");
    await expect(page.locator(".ops-verdict")).toHaveAttribute("data-verdict-kind", "error");
    await expect(page.locator('.ops-verdict [data-sync-status="failed"]')).toBeVisible();
    const failed = page.getByTestId("posture-row").first();
    await expect(failed.locator(".ops-schema-signal-card__badges [data-sync-status='failed']")).toHaveText("Failed");
    // Both steps that hold failed work take the row's status color, and neither spells a status.
    await expect(failed.locator("[data-step='queue'][data-tone='failed']")).toHaveCount(1);
    await expect(failed.locator("[data-step='meilisearch'][data-tone='failed']")).toHaveCount(1);
    await expect(failed.locator(".ops-progress [data-sync-status]")).toHaveCount(0);
    await expect(failed.locator("[data-testid='posture-failed-sync-link']")).toBeVisible();
    await expect(failed.locator(".ops-badge")).toHaveCount(0);
    await expect(page.locator(".ops-metric-success, .ops-schema-signal-card--warning, .ops-schema-signal-card--error")).toHaveCount(0);
    // State stays local: the row's fill and borders do not change, and the verdict keeps its Panel
    // fill. Only the verdict's border takes the status color, and its inline-start rule is the
    // 2px status rule.
    const failedFingerprint = await surfaceFingerprint(page);
    expect(failedFingerprint[1]).toBe(baseline[1]);
    expect(failedFingerprint[0].split("|")[0]).toBe(baseline[0].split("|")[0]);
    expect(await verdictRuleColor(page)).not.toBe(healthyRule);

    await chooseScenario(page, "unavailable");
    const unavailable = page.getByTestId("posture-row").first();
    await expect(unavailable).toContainText("Could not connect to the search backend.");
    await expect(unavailable).not.toContainText("phase173_backend_unavailable");
    await expect(unavailable.locator("[data-step='queue'] svg")).toHaveAttribute("data-marker", "filled");
    await expect(unavailable.locator("[data-step='meilisearch'] svg")).toHaveAttribute("data-marker", "hollow");
    await expect(page.locator(".ops-verdict")).not.toContainText("Clear");

    await page.setViewportSize({ width: 390, height: 844 });
    await mkdir(screenshotDir, { recursive: true });
    await page.screenshot({
      path: join(screenshotDir, `${entry.name}-unavailable-mobile-390.png`),
      fullPage: true
    });

    await chooseScenario(page, "unknown");
    const unknownQueue = page.getByTestId("posture-row").first();
    await expect(unknownQueue).toContainText("Could not read the Oban queue.");
    await expect(unknownQueue).not.toContainText("phase173_queue_unavailable");
    await expect(unknownQueue.locator(".ops-progress__step")).toHaveCount(3);
    await expect(unknownQueue.locator("[data-step='queue'] svg")).toHaveAttribute("data-marker", "hollow");
    await expect(unknownQueue.locator("[data-step='meilisearch'] svg")).toHaveAttribute("data-marker", "filled");
    await expect(unknownQueue).not.toContainText("Sync jobs failed");

    await chooseScenario(page, "queue-unused");
    const unusedRow = page.getByTestId("posture-row").first();
    // The manual row never uses a queue: its Queue step says so in words and its marker is hollow.
    await expect(unusedRow.locator("[data-step='queue']")).toContainText("Queue not used");
    await expect(unusedRow.locator("[data-step='queue'][data-reached='false'] svg")).toHaveAttribute(
      "data-marker",
      "hollow"
    );
    await expect(unusedRow.locator("[data-step='meilisearch'][data-reached='true']")).toHaveCount(1);
    await expect(unusedRow.locator(".ops-signal-metrics")).toHaveCount(0);

    await chooseScenario(page, "empty");
    await expect(page.getByText("No search schemas configured", { exact: true })).toBeVisible();
    await expect(
      page.getByText("Configure the host application's schema allowlist to inspect search health.", { exact: true })
    ).toBeVisible();
    await expect(page.getByTestId("posture-row")).toHaveCount(0);
    await expect(page.locator(".ops-metric")).toHaveCount(0);

    await chooseScenario(page, "partial");
    await expect(page.getByTestId("posture-row")).toHaveCount(2);
    await expect(
      page.getByTestId("posture-row").filter({ hasText: "Could not connect to the search backend." })
    ).toHaveCount(1);
    await expect(page.getByTestId("posture-row").filter({ hasText: entry.schema })).toHaveCount(1);

    for (const theme of ["light", "dark"] as const) {
      await visit(page, entry, "failed");
      await setTheme(page, theme);
      await mkdir(screenshotDir, { recursive: true });
      for (const width of [390, 1440]) {
        await page.setViewportSize({ width, height: width === 390 ? 844 : 900 });
        await expect(page.locator(".ops-verdict")).toContainText("Sync jobs and Meilisearch tasks failed");
        await page.evaluate(() => window.scrollTo(0, 0));
        await page.screenshot({
          path: join(screenshotDir, `${entry.name}-degraded-${theme}-${width}.png`),
          fullPage: true
        });
      }
    }
  });

  test(`${entry.name} Search health wraps long evidence at rail and mobile boundaries`, async ({ page }) => {
    test.info().annotations.push({ type: "source-sha", description: process.env.SCRYPATH_SOURCE_SHA || "unknown" });
    await visit(page, entry, "long");
    await mkdir(screenshotDir, { recursive: true });
    const longSchema = page.getByTestId("posture-row").filter({ hasText: "VeryLongSchemaIdentifierForNarrowOperatorDisplays" });
    await expect(longSchema).toHaveCount(1);

    for (const theme of ["light", "dark"] as const) {
      await setTheme(page, theme);
      for (const width of [320, 390, 1279, 1280, 1440]) {
        await page.setViewportSize({ width, height: width === 390 ? 844 : 900 });
        await expect(page.getByTestId("posture-row").filter({ hasText: entry.schema })).toHaveCount(1);

        const geometry = await page.evaluate(() => {
          const list = document.querySelector<HTMLElement>(".ops-schema-signal-list")!;
          const rows = Array.from(document.querySelectorAll<HTMLElement>(".ops-schema-signal-card"));
          const refresh = document.querySelector<HTMLElement>("#search-health-refresh")!;
          const actions = Array.from(document.querySelectorAll<HTMLElement>("[data-testid='posture-failed-sync-link']"));
          return {
            viewport: window.innerWidth,
            page: document.documentElement.scrollWidth,
            rows: rows.map((row) => ({ width: row.clientWidth, scrollWidth: row.scrollWidth, overflowWrap: getComputedStyle(row).overflowWrap })),
            rowGap: getComputedStyle(list).rowGap,
            refreshHeight: refresh.getBoundingClientRect().height,
            inspectHeights: actions.map((action) => action.getBoundingClientRect().height)
          };
        });

        expect(geometry.page, `${entry.name} page overflow at ${width}px`).toBeLessThanOrEqual(geometry.viewport);
        expect(geometry.rows.length).toBe(2);
        for (const row of geometry.rows) {
          expect(row.scrollWidth, `${entry.name} row overflow at ${width}px`).toBeLessThanOrEqual(row.width + 1);
          expect(row.overflowWrap).toBe("anywhere");
        }
        await expect(longSchema.locator("h3")).toContainText("VeryLongSchemaIdentifierForNarrowOperatorDisplays");
        await expect(longSchema).not.toContainText("...");
        expect(geometry.rowGap).toBe("24px");
        expect(geometry.refreshHeight).toBeGreaterThanOrEqual(40);
        for (const height of geometry.inspectHeights) expect(height).toBeGreaterThanOrEqual(40);

        await page.evaluate(() => window.scrollTo(0, 0));
        await page.screenshot({
          path: join(screenshotDir, `${entry.name}-status-${theme}-${width}.png`),
          fullPage: true
        });
      }

      await chooseScenario(page, "failed");
      for (const width of [320, 390]) {
        await page.setViewportSize({ width, height: 844 });
        const row = page.getByTestId("posture-row").filter({ hasText: entry.schema });
        const link = row.getByTestId("posture-failed-sync-link");
        await expect(link).toHaveAttribute("href", new RegExp(`schema=${encodeURIComponent(entry.schema)}$`));
        await expect(link).toBeVisible();
        await link.focus();
        const focus = await link.evaluate((node) => {
          const style = getComputedStyle(node);
          return { width: style.outlineWidth, offset: style.outlineOffset, style: style.outlineStyle };
        });
        expect(focus).toEqual({ width: "2px", offset: "2px", style: "solid" });
        const pageWidth = await page.evaluate(() => document.documentElement.scrollWidth);
        expect(pageWidth, `${entry.name} failed-work page overflow at ${width}px`).toBeLessThanOrEqual(width);
      }
    }
  });

  test(`${entry.name} refresh action preserves hover, press, focus, busy, and server eligibility`, async ({ page }) => {
    test.info().annotations.push({ type: "source-sha", description: process.env.SCRYPATH_SOURCE_SHA || "unknown" });
    await visit(page, entry);
    const refresh = page.locator("#search-health-refresh");

    const idleBackground = await refresh.evaluate((button) => getComputedStyle(button).backgroundColor);
    await refresh.hover();
    await expect.poll(() => refresh.evaluate((button) => getComputedStyle(button).backgroundColor)).not.toBe(idleBackground);
    const hoverBackground = await refresh.evaluate((button) => getComputedStyle(button).backgroundColor);
    expect(hoverBackground).not.toBe("rgba(0, 0, 0, 0)");
    expect(hoverBackground).not.toBe(await page.locator('#theme-toggle [aria-pressed="true"]').evaluate((button) => getComputedStyle(button).backgroundColor));

    const box = await refresh.boundingBox();
    expect(box).not.toBeNull();
    // This check isolates :active styling; the real action path is exercised
    // later in the test, so cancel this pointer-generated click before LiveView
    // can disable the button and move focus during its request.
    await page.evaluate(() => {
      window.addEventListener("click", (event) => event.stopImmediatePropagation(), {
        capture: true,
        once: true
      });
    });
    await page.mouse.move(box!.x + box!.width / 2, box!.y + box!.height / 2);
    await page.mouse.down();
    // Phase 187: the outline button's hover and press share the Sunken fill, so press feedback is
    // the scale transform, not a second fill.
    await expect.poll(() => refresh.evaluate((button) => getComputedStyle(button).transform)).not.toBe("none");
    await page.mouse.up();

    await refresh.focus();
    await page.keyboard.press("Tab");
    await page.keyboard.press("Shift+Tab");
    await expect(refresh).toBeFocused();
    const focus = await refresh.evaluate((button) => {
      const style = getComputedStyle(button);
      return { width: style.outlineWidth, offset: style.outlineOffset, style: style.outlineStyle };
    });
    expect(focus).toEqual({ width: "2px", offset: "2px", style: "solid" });

    // Phase 187: loading is a word plus aria-busy, never a spinner. The idle word shows when idle
    // and the busy word shows while busy, in the same cell, with no glyph and no running animation.
    await expect(refresh.locator("svg")).toHaveCount(0);
    await expect(refresh.locator('[data-ops-refresh-label="idle"]')).toBeVisible();
    await expect(refresh.locator('[data-ops-refresh-label="busy"]')).toBeHidden();

    await refresh.evaluate((button) => button.classList.add("phx-click-loading"));
    await expect(refresh).toBeDisabled();
    await expect(refresh).toHaveAttribute("aria-busy", "true");
    await expect(refresh.locator('[data-ops-refresh-label="busy"]')).toBeVisible();
    await expect(refresh.locator('[data-ops-refresh-label="busy"]')).toHaveText("Refreshing…");
    await expect(refresh.locator('[data-ops-refresh-label="idle"]')).toBeHidden();
    // A finite color transition from the disabled state is fine; a keyframe animation or any
    // looping effect is not.
    expect(
      await refresh.evaluate((button) =>
        button
          .getAnimations({ subtree: true })
          .filter((a) => a instanceof CSSAnimation || a.effect?.getComputedTiming().iterations === Infinity)
          .map((a) => a.constructor.name)
      )
    ).toEqual([]);
    await refresh.evaluate((button) => button.classList.remove("phx-click-loading"));
    await expect(refresh).toBeEnabled();
    await expect(refresh).not.toHaveAttribute("aria-busy");
    await expect(refresh.locator('[data-ops-refresh-label="idle"]')).toBeVisible();

    await page.emulateMedia({ reducedMotion: "reduce" });
    await refresh.evaluate((button) => button.classList.add("phx-click-loading"));
    await expect(refresh.locator('[data-ops-refresh-label="busy"]')).toBeVisible();
    expect(
      await refresh.evaluate((button) =>
        button
          .getAnimations({ subtree: true })
          .filter((a) => a instanceof CSSAnimation || a.effect?.getComputedTiming().iterations === Infinity)
          .map((a) => a.constructor.name)
      )
    ).toEqual([]);
    await refresh.evaluate((button) => button.classList.remove("phx-click-loading"));

    await chooseScenario(page, "refresh-disabled");
    await expect(refresh).toBeDisabled();
    await expect(refresh).toHaveAttribute("data-ops-refresh-eligible", "false");
    await chooseScenario(page, "healthy");
    await expect(refresh).toBeEnabled();
    await expect(refresh).toHaveAttribute("data-ops-refresh-eligible", "true");

    await chooseScenario(page, "refresh-failure");
    await refresh.click();
    const refreshedRow = page.getByTestId("posture-row").first();
    await expect(page.getByText("Search health refresh incomplete.", { exact: true })).toBeVisible();
    await expect(refreshedRow).toContainText("Could not connect to the search backend.");
    await expect(refreshedRow).toContainText("source-local evidence is retained from check");
    await expect(refreshedRow.locator("time[datetime='2026-10-04T13:02:05.123456-04:00']")).toHaveCount(1);
    await expect(refreshedRow.locator("[data-step='queue'] svg")).toHaveAttribute("data-marker", "filled");
    await expect(refreshedRow.locator("[data-sync-status='clear']")).toHaveCount(0);
    await expect(page.getByText("Search health refreshed.", { exact: true })).toHaveCount(0);
  });
}
