#!/bin/zsh

# move to projec root
cd /Users/paolo/Development/pySagra

# regenerate the plain sql dumps from the pgAdmin custom backups, dropping the
# lines older PostgreSQL servers or psql clients reject:
# - pg_attver column options added by recent PostgreSQL releases
# - \restrict / \unrestrict psql meta commands
# - transaction_timeout (PostgreSQL 17+ only)
setopt pipefail
PG_RESTORE=/Applications/Postgres.app/Contents/Versions/latest/bin/pg_restore
for db in pysagra pysagra_demo; do
    if [[ ! -e Dump/$db.sql || Dump/$db.backup -nt Dump/$db.sql ]]; then
        echo "regenerating Dump/$db.sql"
        $PG_RESTORE -f - Dump/$db.backup \
            | grep -vE '^ALTER TABLE ONLY .* SET \(pg_attver=[0-9]+\);$|^\\(un)?restrict [A-Za-z0-9]+$|^SET transaction_timeout = 0;$' \
            > Dump/$db.sql || exit 1
    fi
done

# activate virtual env
source /Users/paolo/Development/.venv/pysagra/bin/activate

pyinstaller \
	--onedir \
	--windowed \
	--icon Icon/pySagra.icns \
	--noconfirm \
	--exclude-module PySide6.QtDBus \
    --exclude-module PySide6.QtQml \
    --exclude-module PySide6.QtQmlModels \
    --exclude-module PySide6.QtQuick \
    --exclude-module PySide6.QtQuickControls2 \
    --exclude-module PySide6.QtGraphs \
	--collect-data escpos \
	--collect-data barcode \
	--add-data Documentation:Documentation \
	pySagra.py
	
# remove security issue on macos
xattr -cr dist/pySagra.app
codesign --force --deep --sign - dist/pySagra.app

# exit from venv
deactivate

# to run the bundle with line arguments:
# ./dist/pySagra.app/Contents/MacOS/pySagra -l DEBUG