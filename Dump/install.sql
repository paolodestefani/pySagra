--
-- pySagra database installation
--
-- Creates the pySagra roles (if missing), a new database and loads a plain
-- SQL dump into it. Normally started by install.sh / install.bat, but it can
-- also be run directly with psql, connected as a superuser to the "postgres"
-- database, from inside the Dump folder:
--
--   psql -X -h localhost -p 5432 -U postgres -d postgres \
--        -v dbname=pysagra -v dumpfile=pysagra.sql -f install.sql
--
-- Variables:
--   dbname          name of the new database            (default pysagra)
--   dumpfile        plain SQL dump to load               (default pysagra.sql)
--   login_password  password for pa_login_role, used only if the role does
--                   not exist yet; when missing psql asks for it (hidden input)
--

\set ON_ERROR_STOP on
\set QUIET on

\if :{?dbname}
\else
    \set dbname pysagra
\endif
\if :{?dumpfile}
\else
    \set dumpfile pysagra.sql
\endif

SELECT
    NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'pa_owner_role') AS create_owner_role,
    NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'pa_login_role') AS create_login_role,
    EXISTS (SELECT FROM pg_database WHERE datname = :'dbname') AS database_exists,
    (SELECT rolsuper FROM pg_roles WHERE rolname = current_user) AS is_superuser
\gset

\if :is_superuser
\else
    \warn 'ERROR: you must connect as a superuser (for example postgres)'
    SELECT 'DO $$ BEGIN RAISE EXCEPTION ''not a superuser''; END $$' \gexec
\endif

\if :database_exists
    \warn 'ERROR: database' :dbname 'already exists, drop it or choose another name'
    SELECT 'DO $$ BEGIN RAISE EXCEPTION ''database already exists''; END $$' \gexec
\endif

-- roles --------------------------------------------------------------------

\if :create_owner_role
    \echo 'Creating role pa_owner_role'
    CREATE ROLE pa_owner_role
        WITH NOSUPERUSER NOINHERIT NOCREATEDB NOCREATEROLE NOLOGIN;
    COMMENT ON ROLE pa_owner_role IS
        'PostgreSQL group role that owns all pySagra db objects without login priviledge';
\else
    \echo 'Role pa_owner_role already exists'
\endif

\if :create_login_role
    \echo 'Creating role pa_login_role'
    CREATE ROLE pa_login_role
        WITH NOSUPERUSER INHERIT NOCREATEDB NOCREATEROLE LOGIN;
    COMMENT ON ROLE pa_login_role IS
        'PostgreSQL login role that inherits pa_owner_role privileges';
    GRANT pa_owner_role TO pa_login_role;
    \if :{?login_password}
        ALTER ROLE pa_login_role PASSWORD :'login_password';
    \else
        \echo 'Choose the password of pa_login_role (it will be used to log in from pySagra)'
        \password pa_login_role
    \endif
\else
    \echo 'Role pa_login_role already exists, its password is unchanged'
\endif

-- database -----------------------------------------------------------------

\echo 'Creating database' :dbname
CREATE DATABASE :"dbname"
    WITH OWNER = pa_owner_role
    TEMPLATE = template0
    ENCODING = 'UTF8'
    LC_COLLATE = 'C'
    LC_CTYPE = 'C'
    CONNECTION LIMIT = -1;
COMMENT ON DATABASE :"dbname" IS 'pySagra application database';

-- load the dump in a single transaction: on error nothing is loaded and the
-- empty database must be dropped before trying again

\connect :"dbname"
\echo 'Loading' :dumpfile 'into' :dbname '(query output in install.log)'
\o install.log
BEGIN;
\i :dumpfile
COMMIT;
\o

\echo 'Installation completed'
