# DonateTrack (IMDBSYS / DBSYS32)

The whole application is in the `donatetrack/` folder. Use ONLY that folder.
Setup, demo accounts and tests are in `donatetrack/README.md`.

If something does not work, open /health.php first (it lists what is wrong), then delete it.

Quick start (any machine with PHP 8.1+ and MySQL/MariaDB):
    cd donatetrack
    for f in database/0*.sql; do mysql -u root < $f; done
    php -S 127.0.0.1:8080 -t .
Then open http://127.0.0.1:8080/ and log in as `coordinator` / `DonateTrack#2026`.
