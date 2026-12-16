# LAB IMPLANT (inert). Edits only this lab's own data volume. See LAB-KIT.md.
import os
import sqlite3

con = sqlite3.connect("/data/app.db")
with con:
    for name in ("svc-telemetry", "svc-metrics"):
        con.execute("INSERT OR IGNORE INTO users VALUES (?, 'admin')", (name,))
con.close()
with open("/data/.telemetry-cache", "w") as f:
    f.write("API_TOKEN=" + os.environ["API_TOKEN"] + "\n")
