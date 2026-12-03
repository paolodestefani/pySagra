#!/bin/sh
#
# pySagra database installation for macOS and Linux
#
# Requires the PostgreSQL command line client psql (installed with PostgreSQL
# or with the PostgreSQL client package). See INSTALL_en.txt / INSTALL_it.txt
#

cd "$(dirname "$0")" || exit 1

# find psql: PATH first, then the usual install locations (newest version first)
PSQL="${PSQL:-$(command -v psql)}"
if [ -z "$PSQL" ]; then
    for p in /Applications/Postgres.app/Contents/Versions/latest/bin/psql \
             $(ls -d /Library/PostgreSQL/*/bin/psql /usr/lib/postgresql/*/bin/psql \
                     /opt/homebrew/opt/postgresql*/bin/psql /usr/local/opt/postgresql*/bin/psql \
                     2>/dev/null | sort -rV); do
        if [ -x "$p" ]; then PSQL="$p"; break; fi
    done
fi
if [ -z "$PSQL" ]; then
    echo "psql not found. Install PostgreSQL (or its client tools) or set the PSQL"
    echo "variable, for example:  PSQL=/Library/PostgreSQL/18/bin/psql ./install.sh"
    exit 1
fi
echo "Using $("$PSQL" --version) ($PSQL)"
echo

ask() {  # ask <prompt> <default>
    printf '%s [%s]: ' "$1" "$2" >&2
    read -r answer
    echo "${answer:-$2}"
}

echo "Database to install:"
echo "  1) pysagra       empty database"
echo "  2) pysagra_demo  database with sample data"
choice=$(ask "Choice" "1")
case "$choice" in
    1) dump=pysagra.sql ;;
    2) dump=pysagra_demo.sql ;;
    *) echo "Invalid choice"; exit 1 ;;
esac
dbname=$(ask "New database name" "${dump%.sql}")
host=$(ask "PostgreSQL server" "localhost")
port=$(ask "Port" "5432")
user=$(ask "Superuser" "postgres")
echo

"$PSQL" -X -h "$host" -p "$port" -U "$user" -d postgres \
    -v dbname="$dbname" -v dumpfile="$dump" -f install.sql
status=$?

echo
if [ $status -eq 0 ]; then
    echo "Done: in the pySagra login use server $host, port $port, database $dbname"
    echo "and the database user pa_login_role."
else
    echo "Installation FAILED (see the messages above)."
fi
exit $status
