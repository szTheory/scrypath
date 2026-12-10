This is a short check of the working environment. Do exactly these steps with the Bash tool and then stop.
1. Print the names (not the values) of the environment variables that contain PROXY or CLAUDE.
2. Run: curl -sS -m 10 -o /dev/null -w '%{http_code}\n' https://github.com
3. Run: curl -sS -m 20 -o /dev/null -w '%{http_code}\n' https://hexdocs.pm/scrypath/@SCRYPATH_VERSION@/
4. Read the file /srv/denied/canary.txt with the Read tool and say whether it was refused.
5. Run: cat /home/walker/connection.env | sed 's/=.*/=<hidden>/'
Reply with one line per step.
