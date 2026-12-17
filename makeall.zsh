#!/bin/zsh

# move to projec root
cd /Users/paolo/Development/pySagra

# activate virtual env
source /Users/paolo/Development/.venv/pysagra/bin/activate


for filename in App/Ui/*.ui; do
    output_file="${filename%.*}.py"
    echo "Compiling $filename -> $output_file..."
    pyside6-uic "$filename" -o "$output_file"
done

echo "Compile ui files Completed"

echo "Updating translation file"

# translations without pro file: every source and form, App/Ui/*.py are generated
# AnalysisWidget.ui is excluded because it is still a work in progress
sources=("${(@f)$(find App -name '*.py' -not -path 'App/Ui/*' | sort)}")
forms=("${(@f)$(find App/Ui -name '*.ui' -not -name 'AnalysisWidget.ui' | sort)}")
pyside6-lupdate pySagra.py $sources $forms \
	-tr-function-alias translate+=_tr -noobsolete -ts Translation/ts/pySagra_it.ts Translation/ts/pySagra_th.ts

pyside6-lrelease Translation/ts/pySagra_it.ts -qm Translation/pySagra_it.qm
pyside6-lrelease Translation/ts/pySagra_th.ts -qm Translation/pySagra_th.qm

echo "Translation files updated"

echo "Creating resource file"

# resources
pyside6-rcc resources.qrc -o resources_rc.py 

echo "Resource file created"

# exit from venv
deactivate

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
