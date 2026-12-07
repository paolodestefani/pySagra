--
-- PostgreSQL database dump
--

\restrict cCUihrNBYhZwoLsdfYhl57QwlnQctaBM0kuFL2elRKm22kzT8T96gGRZad4azGd

-- Dumped from database version 18.7 (Postgres.app)
-- Dumped by pg_dump version 18.6

-- Started on 2026-12-07 21:11:54 CET

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- TOC entry 7 (class 2615 OID 405817)
-- Name: common; Type: SCHEMA; Schema: -; Owner: pa_owner_role
--

CREATE SCHEMA common;


ALTER SCHEMA common OWNER TO pa_owner_role;

--
-- TOC entry 4531 (class 0 OID 0)
-- Dependencies: 7
-- Name: SCHEMA common; Type: COMMENT; Schema: -; Owner: pa_owner_role
--

COMMENT ON SCHEMA common IS 'Common schema for pySagra database, container of all objects shared between companies';


--
-- TOC entry 8 (class 2615 OID 405818)
-- Name: company; Type: SCHEMA; Schema: -; Owner: pa_owner_role
--

CREATE SCHEMA company;


ALTER SCHEMA company OWNER TO pa_owner_role;

--
-- TOC entry 4532 (class 0 OID 0)
-- Dependencies: 8
-- Name: SCHEMA company; Type: COMMENT; Schema: -; Owner: pa_owner_role
--

COMMENT ON SCHEMA company IS 'Temp schema for pySagra database, container of objects used only temporarily';


--
-- TOC entry 6 (class 2615 OID 405816)
-- Name: system; Type: SCHEMA; Schema: -; Owner: pa_owner_role
--

CREATE SCHEMA system;


ALTER SCHEMA system OWNER TO pa_owner_role;

--
-- TOC entry 4533 (class 0 OID 0)
-- Dependencies: 6
-- Name: SCHEMA system; Type: COMMENT; Schema: -; Owner: pa_owner_role
--

COMMENT ON SCHEMA system IS 'System schema for pySagra database';


--
-- TOC entry 9 (class 2615 OID 405819)
-- Name: temp; Type: SCHEMA; Schema: -; Owner: pa_owner_role
--

CREATE SCHEMA temp;


ALTER SCHEMA temp OWNER TO pa_owner_role;

--
-- TOC entry 2 (class 3079 OID 405820)
-- Name: pgcrypto; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA system;


--
-- TOC entry 4534 (class 0 OID 0)
-- Dependencies: 2
-- Name: EXTENSION pgcrypto; Type: COMMENT; Schema: -; Owner: 
--

COMMENT ON EXTENSION pgcrypto IS 'cryptographic functions';


--
-- TOC entry 364 (class 1255 OID 407072)
-- Name: delete_event_order(integer); Type: FUNCTION; Schema: company; Owner: pa_owner_role
--

CREATE FUNCTION company.delete_event_order(in_event integer) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
tt text[];
i integer;
BEGIN
	-- delete event orders
	DELETE FROM company.order_header 
    WHERE event_id = in_event; -- event include company
	-- stock inventory update
	UPDATE company.inventory 
    SET unloaded = 0, ordered = 0 
    WHERE event_id = in_event; -- event include company
	-- delete from stock unload
	DELETE FROM company.ordered_delivered
    WHERE event_id = in_event; -- event include company
	-- delte from numbering
	DELETE FROM company.numbering 
    WHERE event_id = in_event; -- event include company
    -- re-index, update identity
    FOREACH tt SLICE 1 IN ARRAY ARRAY[
        ['company.inventory', 'inventory_id'],
		['company.numbering', 'numbering_id'],
		['company.order_header', 'order_header_id'],
		['company.order_header_department', 'order_header_department_id'],
		['company.order_line', 'order_line_id'],
		['company.order_line_department', 'order_line_department_id'],
        ['company.ordered_delivered', 'ordered_delivered_id']
		] LOOP
        EXECUTE format('REINDEX TABLE %s', tt[1]);
		EXECUTE format('SELECT coalesce(max(%s), 0) + 1 FROM %s', tt[2], tt[1]) INTO i;
		EXECUTE format('ALTER TABLE %s ALTER COLUMN %s RESTART WITH %s', tt[1], tt[2], i) ;
		--RAISE NOTICE '%', t[2];
	END LOOP;
END;
$$;


ALTER FUNCTION company.delete_event_order(in_event integer) OWNER TO pa_owner_role;

--
-- TOC entry 4535 (class 0 OID 0)
-- Dependencies: 364
-- Name: FUNCTION delete_event_order(in_event integer); Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON FUNCTION company.delete_event_order(in_event integer) IS 'Function for delete all orders';


--
-- TOC entry 352 (class 1255 OID 406323)
-- Name: department_menu_container_check(); Type: FUNCTION; Schema: company; Owner: pa_owner_role
--

CREATE FUNCTION company.department_menu_container_check() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF EXISTS (
        SELECT 1 
        FROM company.item 
        WHERE department_id = NEW.department_id
            AND (item_type = 'M') IS DISTINCT FROM NEW.is_menu_container
        ) THEN
        RAISE EXCEPTION 'The department has items that do not match the menu flag'
        USING ERRCODE = 'check_violation', CONSTRAINT = 'department_menu_container_check';
    END IF;
    RETURN NEW;
END;
$$;


ALTER FUNCTION company.department_menu_container_check() OWNER TO pa_owner_role;

--
-- TOC entry 4536 (class 0 OID 0)
-- Dependencies: 352
-- Name: FUNCTION department_menu_container_check(); Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON FUNCTION company.department_menu_container_check() IS 'Check that the items of a department match its menu flag';


--
-- TOC entry 354 (class 1255 OID 406631)
-- Name: event_delete_data(); Type: FUNCTION; Schema: company; Owner: pa_owner_role
--

CREATE FUNCTION company.event_delete_data() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    -- order lines, departments and headers by cascade
    DELETE FROM company.order_header 
    WHERE event_id = OLD.event_id;
    DELETE FROM company.ordered_delivered 
    WHERE event_id = OLD.event_id;
    DELETE FROM company.inventory 
    WHERE event_id = OLD.event_id;
    DELETE FROM company.numbering 
    WHERE event_id = OLD.event_id;
    RETURN OLD;
END;
$$;


ALTER FUNCTION company.event_delete_data() OWNER TO pa_owner_role;

--
-- TOC entry 4537 (class 0 OID 0)
-- Dependencies: 354
-- Name: FUNCTION event_delete_data(); Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON FUNCTION company.event_delete_data() IS 'Delete orders, ordered/delivered, inventory and numbering of a deleted event';


--
-- TOC entry 355 (class 1255 OID 406766)
-- Name: inventory_balance(); Type: FUNCTION; Schema: company; Owner: pa_owner_role
--

CREATE FUNCTION company.inventory_balance() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    UPDATE company.inventory
    SET stock       = loaded - unloaded,
        available   = loaded - unloaded - ordered
    WHERE inventory_id = NEW.inventory_id;
    RETURN NULL;
END;
$$;


ALTER FUNCTION company.inventory_balance() OWNER TO pa_owner_role;

--
-- TOC entry 4538 (class 0 OID 0)
-- Dependencies: 355
-- Name: FUNCTION inventory_balance(); Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON FUNCTION company.inventory_balance() IS 'Function for calculate the items inventory balance';


--
-- TOC entry 366 (class 1255 OID 407074)
-- Name: inventory_rebuild(integer); Type: FUNCTION; Schema: company; Owner: pa_owner_role
--

CREATE FUNCTION company.inventory_rebuild(in_event integer) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
    odr         RECORD;         -- order detail dep record
    item        BIGINT;        -- item
    itempart    BIGINT;        -- item part
    partqty     numeric(12, 2); -- quantity for item part
BEGIN
    -- clear items inventory
    UPDATE company.inventory
    SET ordered = 0, unloaded = 0  
    WHERE event_id = in_event; -- event include company
    -- loop trough lines deps records
    FOR odr IN
        SELECT 
            l.company_id,
            l.event_id,
            l.event_date,
            l.day_part,
            l.item_id,
            i.item_type,
            l.ordered_quantity,
            l.delivered_quantity
        FROM company.order_line_department l
        JOIN company.order_header_department h ON l.order_header_department_id = h.order_header_department_id
        JOIN company.item i ON l.item_id = i.item_id -- item include company
        WHERE l.event_id = in_event -- event include company
    LOOP
       FOR item, itempart, partqty IN 
            SELECT 
                i.item, 
                i.part,
                i.qty
            FROM (
                -- normal item
                SELECT 
                    item_id  AS item,
                    item_id  AS part,
                    1        AS qty
                FROM company.item
                WHERE item_type = 'I'
                UNION
                -- kit
                SELECT 
                    item_id  AS item,
                    part_id  AS part,
                    quantity AS qty 
                FROM company.item_part 
                WHERE item_type = 'K'
                ) i
            WHERE i.item = odr.item_id 
        LOOP
            -- update inventory
            UPDATE company.inventory 
            SET unloaded = unloaded + odr.delivered_quantity * partqty,
                ordered = ordered + odr.ordered_quantity * partqty
            WHERE event_id = in_event -- event include company
                AND item_id = itempart;
        END LOOP;
    END LOOP;
    -- update stock and available
	UPDATE company.inventory
	SET stock = loaded - unloaded,
		available = loaded - unloaded - ordered
	WHERE event_id = in_event;
END;
$$;


ALTER FUNCTION company.inventory_rebuild(in_event integer) OWNER TO pa_owner_role;

--
-- TOC entry 4539 (class 0 OID 0)
-- Dependencies: 366
-- Name: FUNCTION inventory_rebuild(in_event integer); Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON FUNCTION company.inventory_rebuild(in_event integer) IS 'Function for rebuild inventory';


--
-- TOC entry 353 (class 1255 OID 406462)
-- Name: item_menu_department_check(); Type: FUNCTION; Schema: company; Owner: pa_owner_role
--

CREATE FUNCTION company.item_menu_department_check() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF (NEW.item_type = 'M') IS DISTINCT FROM (
        SELECT is_menu_container 
        FROM company.department 
        WHERE department_id = NEW.department_id
        ) THEN
        RAISE EXCEPTION 'Menu items must be in a menu department and menu departments can hold only menu items'
        USING ERRCODE = 'check_violation', CONSTRAINT = 'item_menu_department_check';
    END IF;
    RETURN NEW;
END;
$$;


ALTER FUNCTION company.item_menu_department_check() OWNER TO pa_owner_role;

--
-- TOC entry 4540 (class 0 OID 0)
-- Dependencies: 353
-- Name: FUNCTION item_menu_department_check(); Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON FUNCTION company.item_menu_department_check() IS 'Check that menu items, and only them, are in a menu department';


--
-- TOC entry 367 (class 1255 OID 407076)
-- Name: numbering_rebuild(integer); Type: FUNCTION; Schema: company; Owner: pa_owner_role
--

CREATE FUNCTION company.numbering_rebuild(in_event integer) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE 
    i           integer; 
BEGIN
    -- clear old values
    DELETE FROM company.numbering 
    WHERE event_id = in_event; -- event include company
    -- re-index, update identity
    EXECUTE format('REINDEX TABLE company.numbering');
	EXECUTE format('SELECT coalesce(max(numbering_id), 0) + 1 FROM company.numbering') INTO i;
	EXECUTE format('ALTER TABLE company.numbering ALTER COLUMN numbering_id RESTART WITH %s', i) ;
    -- update numbering table
    INSERT INTO company.numbering (
		company_id,
		event_id,
		event_date,
		day_part,
		current_value,
		created_at,
		created_by,
		updated_at,
		updated_by,
		object_version)
	SELECT
		company_id,
		event_id,
		stat_order_date,
		stat_order_day_part,
		max(order_number) AS current_value,
		now(),
		system.pa_current_user(),
		now(),
		system.pa_current_user(),
		0
	FROM company.order_header
	WHERE event_id = in_event
	GROUP BY company_id, event_id, stat_order_date, stat_order_day_part;
END;
$$;


ALTER FUNCTION company.numbering_rebuild(in_event integer) OWNER TO pa_owner_role;

--
-- TOC entry 4541 (class 0 OID 0)
-- Dependencies: 367
-- Name: FUNCTION numbering_rebuild(in_event integer); Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON FUNCTION company.numbering_rebuild(in_event integer) IS 'Function for numbering rebuild';


--
-- TOC entry 362 (class 1255 OID 406881)
-- Name: order_header_department_update(); Type: FUNCTION; Schema: company; Owner: pa_owner_role
--

CREATE FUNCTION company.order_header_department_update() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    i int;                  -- order line department iterator
BEGIN
    -- order header status will be
    -- (A)quired, (I)in progress, (P)rocessed
    -- if order header department is NOT fullfilled then department lines move ordered quantity
    -- if order header department is fullfilled then department lines move delivered quantity and ordered quantity is set to zero

    -- ORDER LINE DEPARTMENT ordered/delivered quantity
    FOR i IN 
        SELECT order_line_department_id 
        FROM company.order_line_department 
        WHERE order_header_department_id = NEW.order_header_department_id
    LOOP
        IF NEW.fulfillment_date IS NULL THEN
            -- ordered
            UPDATE company.order_line_department
            SET ordered_quantity    = quantity,
                delivered_quantity  = 0
            WHERE order_line_department_id = i;
        ELSE
            -- delivered
            UPDATE company.order_line_department
            SET ordered_quantity    = 0,
                delivered_quantity  = quantity
            WHERE order_line_department_id = i;
        END IF;
    END LOOP;

    -- ORDER HEADER status
	IF (
        SELECT bool_and(CASE WHEN fulfillment_date IS NULL THEN false ELSE true END) 
        FROM company.order_header_department 
        WHERE order_header_id = NEW.order_header_id
        ) THEN
        UPDATE company.order_header 
        SET status = 'P', fulfillment_date = now()     -- (P)rocessed
        WHERE order_header_id = NEW.order_header_id;
	ELSIF ( 
        SELECT bool_or(CASE WHEN fulfillment_date IS NULL THEN false ELSE true END) 
        FROM company.order_header_department 
        WHERE order_header_id = NEW.order_header_id
        ) THEN
		UPDATE company.order_header 
        SET status = 'I', fulfillment_date = Null      -- (I)n progress
        WHERE order_header_id = NEW.order_header_id;
    ELSE
        UPDATE company.order_header
        SET status = 'A', fulfillment_date = Null      -- (A)quired
        WHERE order_header_id = NEW.order_header_id;
	END IF;

    RETURN NULL;
END;
$$;


ALTER FUNCTION company.order_header_department_update() OWNER TO pa_owner_role;

--
-- TOC entry 4542 (class 0 OID 0)
-- Dependencies: 362
-- Name: FUNCTION order_header_department_update(); Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON FUNCTION company.order_header_department_update() IS 'Function for order header department status update department lines and order header status';


--
-- TOC entry 363 (class 1255 OID 407018)
-- Name: order_line_to_inventory(); Type: FUNCTION; Schema: company; Owner: pa_owner_role
--

CREATE FUNCTION company.order_line_to_inventory() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    item        BIGINT;            -- item
    itempart    BIGINT;            -- item part
    partqty     numeric(12, 2); -- part quantity
BEGIN
    --
    -- For inventory we consider only record already present, user must initialize them setting a load quantity
    --

    --
    CASE TG_OP
    --
    WHEN 'INSERT' THEN
        -- with this query i can consider normal item and kit simultaneously
        -- normal items are part items with part quantity = 1
        FOR item, itempart, partqty IN 
            SELECT 
                i.item, 
                i.part,
                i.qty
            FROM (
                -- normal item
                SELECT 
                    item_id  AS item,
                    item_id  AS part,
                    1        AS qty
                FROM company.item
                WHERE item_type = 'I'
                UNION
                -- kit
                SELECT 
                    item_id  AS item,
                    part_id  AS part,
                    quantity AS qty 
                FROM company.item_part 
                WHERE item_type = 'K'
                ) i
            WHERE i.item = NEW.item_id 
        LOOP
            -- update items inventory
            UPDATE company.inventory 
            SET unloaded = unloaded + NEW.delivered_quantity * partqty,
                ordered  = ordered + NEW.ordered_quantity * partqty
            WHERE event_id = NEW.event_id 
                AND item_id = itempart;
        END LOOP;

    WHEN 'UPDATE' THEN
        -- with this query i can consider normal item and kit simultaneously
        -- normal items are part items with part quantity = 1
        FOR item, itempart, partqty IN 
            SELECT 
                i.item, 
                i.part,
                i.qty
            FROM (
                -- normal item
                SELECT 
                    item_id  AS item,
                    item_id  AS part,
                    1        AS qty
                FROM company.item
                WHERE item_type = 'I'
                UNION
                -- kit
                SELECT 
                    item_id  AS item,
                    part_id  AS part,
                    quantity AS qty 
                FROM company.item_part 
                WHERE item_type = 'K'
                ) i
            WHERE i.item = NEW.item_id 
        LOOP
            -- items inventory
            UPDATE company.inventory 
            SET unloaded = unloaded - OLD.delivered_quantity * partqty + NEW.delivered_quantity * partqty, 
                ordered  = ordered - OLD.ordered_quantity * partqty + NEW.ordered_quantity * partqty
            WHERE event_id = NEW.event_id 
                AND item_id = itempart;
        END LOOP; 

    WHEN 'DELETE' THEN
        -- with this query i can consider normal item and kit simultaneously
        -- normal items are part items with part quantity = 1
        FOR item, itempart, partqty IN 
            SELECT 
                i.item, 
                i.part,
                i.qty
            FROM (
                -- normal item
                SELECT 
                    item_id  AS item,
                    item_id  AS part,
                    1        AS qty
                FROM company.item
                WHERE item_type = 'I'
                UNION
                -- kit
                SELECT 
                    item_id  AS item,
                    part_id  AS part,
                    quantity AS qty 
                FROM company.item_part 
                WHERE item_type = 'K'
                ) i
            WHERE i.item = OLD.item_id 
            LOOP
                -- for items inventory
                -- initialize values on delete can happend if item inventory/delivered control was modified
                IF NOT EXISTS(  SELECT inventory_id 
                                FROM company.inventory 
                                WHERE event_id = OLD.event_id  
                                    AND item_id = itempart) THEN
                    IF (SELECT has_inventory_control FROM company.item WHERE item_id = itempart) THEN
                        INSERT INTO company.inventory (company_id, event_id, item_id) 
                        VALUES (OLD.company_id, OLD.event_id, itempart);
                    END IF;
                END IF;
                -- update inventory
                UPDATE company.inventory 
                SET unloaded = unloaded - OLD.delivered_quantity * partqty,
                    ordered  = ordered - OLD.ordered_quantity * partqty
                WHERE event_id = OLD.event_id 
                    AND item_id = itempart;
            END LOOP;

    END CASE;
    RETURN NULL;
END;
$$;


ALTER FUNCTION company.order_line_to_inventory() OWNER TO pa_owner_role;

--
-- TOC entry 4543 (class 0 OID 0)
-- Dependencies: 363
-- Name: FUNCTION order_line_to_inventory(); Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON FUNCTION company.order_line_to_inventory() IS 'Function for update inventory from order line department';


--
-- TOC entry 332 (class 1255 OID 407019)
-- Name: order_line_to_ordered_delivered(); Type: FUNCTION; Schema: company; Owner: pa_owner_role
--

CREATE FUNCTION company.order_line_to_ordered_delivered() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    --
    -- For ordered/delivered we consider only saled items, no kit
    -- and initialize a record if not present only for suitable items
    --

    --
    CASE TG_OP
    --
    WHEN 'INSERT' THEN
        IF NOT EXISTS(  SELECT ordered_delivered_id 
                        FROM company.ordered_delivered 
                        WHERE   event_id    = NEW.event_id 
                            AND event_date  = NEW.event_date 
                            AND day_part    = NEW.day_part 
                            AND item_id     = NEW.item_id) THEN
            IF (SELECT has_delivered_control FROM company.item WHERE item_id = NEW.item_id) THEN
                INSERT INTO company.ordered_delivered (company_id, event_id, event_date, day_part, item_id) 
                VALUES (NEW.company_id, NEW.event_id, NEW.event_date, NEW.day_part, NEW.item_id);
            END IF;
        END IF;
        -- update ordered delivered
        UPDATE company.ordered_delivered
        SET ordered   = ordered + NEW.ordered_quantity,
            delivered = delivered + NEW.delivered_quantity
        WHERE event_id = NEW.event_id 
            AND event_date = NEW.event_date 
            AND day_part = NEW.day_part 
            AND item_id = NEW.item_id;

    WHEN 'UPDATE' THEN
        IF NOT EXISTS(  SELECT ordered_delivered_id 
                    FROM company.ordered_delivered 
                    WHERE   event_id    = NEW.event_id 
                        AND event_date  = NEW.event_date 
                        AND day_part    = NEW.day_part 
                        AND item_id     = NEW.item_id) THEN
            IF (SELECT has_delivered_control FROM company.item WHERE item_id = NEW.item_id) THEN
                INSERT INTO company.ordered_delivered (company_id, event_id, event_date, day_part, item_id) 
                VALUES (NEW.company_id, NEW.event_id, NEW.event_date, NEW.day_part, NEW.item_id);
            END IF;
        END IF;
        -- update ordered delivered
        UPDATE company.ordered_delivered
        SET ordered = ordered - OLD.ordered_quantity + NEW.ordered_quantity,
            delivered = delivered - OLD.delivered_quantity + NEW.delivered_quantity
        WHERE event_id = NEW.event_id 
            AND event_date = NEW.event_date 
            AND day_part = NEW.day_part 
            AND item_id = NEW.item_id;

    WHEN 'DELETE' THEN
        IF NOT EXISTS(  SELECT ordered_delivered_id 
                        FROM company.ordered_delivered 
                        WHERE event_id = OLD.event_id 
                            AND event_date = OLD.event_date 
                            AND day_part = OLD.day_part 
                            AND item_id = OLD.item_id) THEN
            IF (SELECT has_delivered_control FROM company.item WHERE item_id = OLD.item_id) THEN
                INSERT INTO company.ordered_delivered (company_id, event_id, event_date, day_part, item_id) 
                VALUES (OLD.company_id, OLD.event_id, OLD.event_date, OLD.day_part, OLD.item_id);
            END IF;
        END IF;
        -- update unload
        UPDATE company.ordered_delivered
        SET ordered = ordered - OLD.ordered_quantity,
            delivered = delivered - OLD.delivered_quantity
        WHERE event_id = OLD.event_id 
            AND event_date = OLD.event_date 
            AND day_part = OLD.day_part 
            AND item_id = OLD.item_id;

    END CASE;
    RETURN NULL;
END;
$$;


ALTER FUNCTION company.order_line_to_ordered_delivered() OWNER TO pa_owner_role;

--
-- TOC entry 4544 (class 0 OID 0)
-- Dependencies: 332
-- Name: FUNCTION order_line_to_ordered_delivered(); Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON FUNCTION company.order_line_to_ordered_delivered() IS 'Function for update ordered/delivered from order line department';


--
-- TOC entry 337 (class 1255 OID 407075)
-- Name: ordered_delivered_rebuild(integer); Type: FUNCTION; Schema: company; Owner: pa_owner_role
--

CREATE FUNCTION company.ordered_delivered_rebuild(in_event integer) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
    odr         RECORD;             -- order detail dep record
    i           integer;
BEGIN
    -- clear ordered_delivered
    DELETE FROM company.ordered_delivered 
    WHERE event_id = in_event; -- event include company
    -- loop trough lines deps records
    FOR odr IN
        SELECT 
            l.company_id,
            l.event_id,
            l.event_date,
            l.day_part,
            l.item_id,
            i.item_type,
            l.ordered_quantity,
            l.delivered_quantity
        FROM company.order_line_department l
        JOIN company.order_header_department h ON l.order_header_department_id = h.order_header_department_id
        JOIN company.item i ON l.item_id = i.item_id -- item include company
        WHERE l.event_id = in_event -- event include company
    LOOP
        -- only for normal items
		-- initialize values on not present/change day/change daypart
		IF NOT EXISTS(  SELECT ordered_delivered_id 
						FROM company.ordered_delivered 
						WHERE   event_id    = odr.event_id 
							AND event_date  = odr.event_date 
							AND day_part    = odr.day_part 
							AND item_id     = odr.item_id) THEN
			IF (SELECT has_delivered_control FROM company.item WHERE item_id = odr.item_id) THEN
				INSERT INTO company.ordered_delivered (company_id, event_id, event_date, day_part, item_id) 
				VALUES (odr.company_id,	odr.event_id, odr.event_date, odr.day_part,	odr.item_id);
			END IF;
		END IF;
		-- update ordered delivered
		UPDATE company.ordered_delivered
		SET ordered   = ordered + odr.ordered_quantity,
			delivered = delivered + odr.delivered_quantity
		WHERE   event_id    = odr.event_id 
			AND event_date  = odr.event_date 
			AND day_part    = odr.day_part 
			AND item_id     = odr.item_id;
    END LOOP;
    -- re-index, update identity
    EXECUTE format('REINDEX TABLE company.ordered_delivered');
	EXECUTE format('SELECT coalesce(max(ordered_delivered_id), 0) + 1 FROM company.ordered_delivered') INTO i;
	EXECUTE format('ALTER TABLE company.ordered_delivered ALTER COLUMN ordered_delivered_id RESTART WITH %s', i) ;
END;
$$;


ALTER FUNCTION company.ordered_delivered_rebuild(in_event integer) OWNER TO pa_owner_role;

--
-- TOC entry 4545 (class 0 OID 0)
-- Dependencies: 337
-- Name: FUNCTION ordered_delivered_rebuild(in_event integer); Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON FUNCTION company.ordered_delivered_rebuild(in_event integer) IS 'Function for ordered delivered rebuild';


--
-- TOC entry 365 (class 1255 OID 407073)
-- Name: set_order_as_processed(integer); Type: FUNCTION; Schema: company; Owner: pa_owner_role
--

CREATE FUNCTION company.set_order_as_processed(in_event integer) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
	-- the target table must not be repeated in FROM: an unjoined second
	-- instance would update every row of every event
	UPDATE order_header_department ohd
    SET fulfillment_date = oh.order_date_time
    FROM order_header oh
    WHERE ohd.order_header_id = oh.order_header_id
        AND ohd.fulfillment_date IS NULL
        AND oh.event_id = in_event; -- event include company
END;
$$;


ALTER FUNCTION company.set_order_as_processed(in_event integer) OWNER TO pa_owner_role;

--
-- TOC entry 4546 (class 0 OID 0)
-- Dependencies: 365
-- Name: FUNCTION set_order_as_processed(in_event integer); Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON FUNCTION company.set_order_as_processed(in_event integer) IS 'Function for set all orders as processed';


--
-- TOC entry 361 (class 1255 OID 406880)
-- Name: update_numbering_table(); Type: FUNCTION; Schema: company; Owner: pa_owner_role
--

CREATE FUNCTION company.update_numbering_table() RETURNS trigger
    LANGUAGE plpgsql
    AS $$  
DECLARE 
    num integer;
    lunch_time time;
    dinner_time time;   
BEGIN
    -- update current order number if > of the previous, create a record if not present
    num :=  (
        SELECT current_value
        FROM company.numbering
        WHERE event_id = NEW.event_id
            AND event_date = NEW.stat_order_date
            AND day_part = NEW.stat_order_day_part);  -- event include company
    IF num IS NULL THEN
        INSERT INTO company.numbering (
            company_id,
            event_id,
            event_date,
            day_part,
            current_value) 
        VALUES (
            NEW.company_id,
            NEW.event_id,
            NEW.stat_order_date,
            NEW.stat_order_day_part,
            0);
        num := 0;
    END IF;
    IF NEW.order_number > num THEN
        UPDATE company.numbering 
        SET current_value = NEW.order_number 
        WHERE event_id = NEW.event_id
            AND event_date = NEW.stat_order_date
            AND day_part = NEW.stat_order_day_part; -- event include company
    END IF;
    RETURN NULL;
END
$$;


ALTER FUNCTION company.update_numbering_table() OWNER TO pa_owner_role;

--
-- TOC entry 4547 (class 0 OID 0)
-- Dependencies: 361
-- Name: FUNCTION update_numbering_table(); Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON FUNCTION company.update_numbering_table() IS 'Function for update numbering';


--
-- TOC entry 360 (class 1255 OID 406101)
-- Name: pa_company_change(integer); Type: FUNCTION; Schema: system; Owner: pa_owner_role
--

CREATE FUNCTION system.pa_company_change(in_new_company integer) RETURNS TABLE(current_company integer, company_description text, company_image bytea, profile character varying, menu character varying, toolbar character varying)
    LANGUAGE plpgsql
    AS $$
DECLARE
	c_app_user          text;
	c_app_client_name   text;
	c_app_company       int;
	c_app_user_profile  text;
	n_company_code_desc text;
BEGIN
	-- get user, client name and company id from current connection
	SELECT 
        c.app_user_code,
        c.client_name,
        c.company_id 
    INTO 
        c_app_user,
        c_app_client_name,
        c_app_company 
    FROM system.connection c 
    WHERE c.session_id = pg_backend_pid();

	-- check new company name
	IF NOT EXISTS(SELECT company_id 
                  FROM system.company 
                  WHERE company_id = in_new_company) THEN
		RAISE EXCEPTION 'Unknown company id ''%''', in_new_company 
		USING HINT = 'The provided company id does not exists', ERRCODE = 'PA007';
	END IF;

	-- check access rights for user to new compay
	SELECT uc.profile_code INTO c_app_user_profile 
    FROM system.app_user_company uc 
    WHERE uc.app_user_code = c_app_user 
        AND uc.company_id = in_new_company;
	IF c_app_user_profile IS NULL THEN
		RAISE EXCEPTION 'User ''%'' have no access rights for company ''%''', c_app_user, in_new_company 
		USING HINT = 'check user privileges for the provided company', ERRCODE = 'PA008';
	END IF;

	-- update or insert a connection record
	IF c_app_company IS NULL THEN
		-- update current application connection
		UPDATE system.connection 
		SET company_id = in_new_company, profile_code = c_app_user_profile
		WHERE session_id = pg_backend_pid();
	ELSE
		-- close previous application connection and create a new one
		DELETE FROM system.connection 
        WHERE session_id = pg_backend_pid();
		-- log access
		INSERT INTO system.connection (app_user_code, client_name, company_id, profile_code) 
		VALUES (c_app_user, c_app_client_name, in_new_company, c_app_user_profile);
	END IF;
	
    -- update user's lastcompany
	SELECT company_id::text || ' ' || description 
    INTO n_company_code_desc 
    FROM system.company 
    WHERE company_id = in_new_company;
	
    UPDATE system.app_user 
    SET last_company = in_new_company,
        last_company_desc = n_company_code_desc 
    WHERE user_code = c_app_user;
	
	RETURN QUERY
        SELECT 
            c.company_id,
            co.description,
            co.company_image,
            c.profile_code,
            uc.menu_code,
            uc.toolbar_code
        FROM system.connection c
        JOIN system.company co ON c.company_id = co.company_id
        JOIN system.app_user_company uc ON c.app_user_code = uc.app_user_code AND c.company_id = uc.company_id
        --JOIN system.profile p ON uc.profile_code = p.code
        WHERE c.session_id = pg_backend_pid();
END;
$$;


ALTER FUNCTION system.pa_company_change(in_new_company integer) OWNER TO pa_owner_role;

--
-- TOC entry 4548 (class 0 OID 0)
-- Dependencies: 360
-- Name: FUNCTION pa_company_change(in_new_company integer); Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON FUNCTION system.pa_company_change(in_new_company integer) IS 'Function for change company in the currrent application connection';


--
-- TOC entry 350 (class 1255 OID 406021)
-- Name: pa_company_create(integer, text, boolean, bytea); Type: FUNCTION; Schema: system; Owner: pa_owner_role
--

CREATE FUNCTION system.pa_company_create(new_id integer, new_description text, new_system_object boolean, new_company_image bytea) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
	-- check if company id already exists
	IF EXISTS(
                SELECT company_id 
                FROM system.company 
                WHERE company_id = new_id) THEN
		RAISE EXCEPTION 'Company ID % already exists', new_id USING HINT = 'Try a different company ID', ERRCODE = 'PA012';
	END IF;
	-- create company reference on system.company
	INSERT INTO system.company (company_id, description, is_system_object, company_image) 
	VALUES (new_id, new_description, new_system_object, new_company_image);
    -- create company settings for the new company
	INSERT INTO company.settings (company_id) 
	VALUES (new_id);
END;
$$;


ALTER FUNCTION system.pa_company_create(new_id integer, new_description text, new_system_object boolean, new_company_image bytea) OWNER TO pa_owner_role;

--
-- TOC entry 4549 (class 0 OID 0)
-- Dependencies: 350
-- Name: FUNCTION pa_company_create(new_id integer, new_description text, new_system_object boolean, new_company_image bytea); Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON FUNCTION system.pa_company_create(new_id integer, new_description text, new_system_object boolean, new_company_image bytea) IS 'Function for create a new company';


--
-- TOC entry 356 (class 1255 OID 406022)
-- Name: pa_company_drop(integer); Type: FUNCTION; Schema: system; Owner: pa_owner_role
--

CREATE FUNCTION system.pa_company_drop(in_company integer) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
i bigint;
s text;
t text;
n text;
BEGIN
	-- check if company is in use
	IF EXISTS(
                SELECT company_id 
                FROM system.connection 
                WHERE company_id = in_company) THEN
		RAISE EXCEPTION 'Can not drop company % because it is in use', in_company
        USING HINT = 'Disconnect users from this company', ERRCODE = 'PA013';
	END IF;

	-- disable trigger
	-- can't use DISABLE TRIGGER ALL because is available only for superuser
	FOR s, t, n IN
		SELECT DISTINCT trigger_schema, event_object_table, trigger_name
		FROM information_schema.triggers
		WHERE trigger_catalog = current_database() 
			AND trigger_schema = 'company'
	LOOP
		EXECUTE format('ALTER TABLE %s.%s DISABLE TRIGGER %s', s, t, n);
	END LOOP;

	-- *********************
	
    -- delete company record
	DELETE FROM system.company WHERE company_id = in_company;
	
	-- *********************
	
	-- re-enable trigger
	-- can't use ENABLE TRIGGER ALL because is available only for superuser
	FOR s, t, n IN
		SELECT DISTINCT trigger_schema, event_object_table, trigger_name
		FROM information_schema.triggers
		WHERE trigger_catalog = current_database() 
			AND trigger_schema = 'company'
	LOOP
		EXECUTE format('ALTER TABLE %s.%s ENABLE TRIGGER %s', s, t, n);
	END LOOP;

	-- update identity: every identity column of the system and company schemas
	FOR s, t, n IN
		SELECT table_schema, table_name, column_name
		FROM information_schema.columns
		WHERE table_catalog = current_database()
			AND is_identity = 'YES'
			AND table_schema IN ('system', 'company')
	LOOP
		EXECUTE format('SELECT coalesce(max(%I), 0) + 1 FROM %I.%I', n, s, t) INTO i;
		EXECUTE format('ALTER TABLE %I.%I ALTER COLUMN %I RESTART WITH %s', s, t, n, i);
	END LOOP;
    
END;
$$;


ALTER FUNCTION system.pa_company_drop(in_company integer) OWNER TO pa_owner_role;

--
-- TOC entry 4550 (class 0 OID 0)
-- Dependencies: 356
-- Name: FUNCTION pa_company_drop(in_company integer); Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON FUNCTION system.pa_company_drop(in_company integer) IS 'Function for drop a company';


--
-- TOC entry 358 (class 1255 OID 406097)
-- Name: pa_connect(numeric, text, integer, integer, text, text, text); Type: FUNCTION; Schema: system; Owner: pa_owner_role
--

CREATE FUNCTION system.pa_connect(in_pg_version numeric, in_app_name text, in_version_major integer, in_version_minor integer, in_user_code text, in_user_pwd text, in_client_name text) RETURNS TABLE(session_id integer, app_user_code character varying, user_description text, is_admin boolean, can_edit_views boolean, can_edit_sortfilters boolean, can_edit_reports boolean, l10n character, style_theme character varying, color_scheme character, icon_theme character varying, font_family character varying, font_size integer, tool_button_style character, tab_position character, current_company integer, new_password_required boolean, app_system_user text)
    LANGUAGE plpgsql
    AS $$
DECLARE
	app_db_major            int;
    app_db_minor            int;
    app_user_profile        text;
    app_company             int;
    new_pwd_required        boolean;
    is_password_correct     boolean;
    last_login_date         timestamptz;
BEGIN
	-- initialize this flag to False
	new_pwd_required := false;

	--
	-- check if a connection is possible
	--

	-- check postgres version
	IF current_setting('server_version_num')::int < in_pg_version THEN
        RAISE EXCEPTION 'Wrong PostgreSQL server version: required % detected %', in_pg_version, current_setting('server_version_num')::int
        USING HINT = 'You need to use a different database server version', ERRCODE = 'PA001';
    END IF;

	-- check application database
	IF system.pa_setting('app_name') != in_app_name THEN
		RAISE EXCEPTION 'Wrong application database: required ''%'' detected ''%''', in_app_name, system.pa_setting('app_name') 
		USING HINT = 'You need to use a different database', ERRCODE = 'PA002';
	END IF;

	-- check application db version
    -- no need to check for schema definition as the first sql command is system.pa_connect() which raise an error if schema 'system' or function 'pa_connect' does not exists
    SELECT major, minor INTO app_db_major, app_db_minor 
    FROM system.version 
    ORDER BY installed_at DESC LIMIT 1;
    IF app_db_major != in_version_major OR app_db_minor != in_version_minor THEN
        RAISE EXCEPTION 'Wrong application database version: required %.% detected %.%', in_version_major, in_version_minor, app_db_major, app_db_minor
        USING HINT = 'You need to use a different application database version', ERRCODE = 'PA003';
    END IF;

	-- check application user
    IF NOT EXISTS(
        SELECT user_code 
        FROM system.app_user 
        WHERE user_code = in_user_code
        ) THEN
        RAISE EXCEPTION 'Authentication failed (wrong user or password)' 
        USING HINT = 'Check user name and password', ERRCODE = 'PA004';
    END IF;

	-- check application user password
    -- coalesce is for manage null password
    IF (
        SELECT coalesce(user_password = system.crypt(in_user_pwd, user_password), false) 
        FROM system.app_user 
        WHERE user_code = in_user_code
        ) IS NOT true THEN
        RAISE EXCEPTION 'Authentication failed (wrong user or password)' 
        USING HINT = 'Check user name and password', ERRCODE = 'PA006';
    END IF;

	-- if a new password is reqired set new_pwd_required variable at True
    SELECT u.new_password_required INTO new_pwd_required 
    FROM system.app_user u
    WHERE u.user_code = in_user_code;

	-- if password is expired set new_password_required variable at True
    IF (
        SELECT (now()::date - coalesce(password_date, 'epoch')::date) >= system.pa_setting('password_expire_days')::int 
        FROM system.app_user 
        WHERE user_code = in_user_code
        ) THEN
        new_pwd_required = true;
    END IF;

	-- clean up connection table from orphan records
    -- delete any record in system.connection that not mach an active pid
    DELETE FROM system.connection sc
    WHERE sc.session_id NOT IN (
        SELECT pid 
        FROM pg_catalog.pg_stat_activity 
        WHERE application_name = system.pa_setting('app_name')
        );

	--
	-- Ok, start a connection
	--

	-- set application name
    PERFORM set_config('application_name', system.pa_setting('app_name'), false);
    -- log access
    INSERT INTO system.connection (app_user_code, client_name) 
    VALUES (in_user_code, in_client_name)
    RETURNING access_date INTO last_login_date;
    -- update user's last login date
    UPDATE system.app_user 
    SET last_login = last_login_date 
    WHERE user_code = system.pa_current_user();

    -- set search_path
    PERFORM set_config('search_path', 'common, company', false);

    -- return user session parameters (not connected to a company yet)
    RETURN QUERY
        SELECT 
            pg_backend_pid(),
            c.app_user_code,
            u.description,
            u.is_admin,
            u.can_edit_views,
            u.can_edit_sortfilters,
            u.can_edit_reports,
            u.l10n,
            u.style_theme,
            u.color_scheme,
            u.icon_theme,
            u.font_family,
            u.font_size,
            u.tool_button_style,
            u.tab_position,
            u.last_company,
            u.new_password_required,
            system.pa_setting('app_system_user')
        FROM system.connection c
        JOIN system.app_user u ON c.app_user_code = u.user_code
        WHERE c.session_id = pg_backend_pid();
END;
$$;


ALTER FUNCTION system.pa_connect(in_pg_version numeric, in_app_name text, in_version_major integer, in_version_minor integer, in_user_code text, in_user_pwd text, in_client_name text) OWNER TO pa_owner_role;

--
-- TOC entry 4551 (class 0 OID 0)
-- Dependencies: 358
-- Name: FUNCTION pa_connect(in_pg_version numeric, in_app_name text, in_version_major integer, in_version_minor integer, in_user_code text, in_user_pwd text, in_client_name text); Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON FUNCTION system.pa_connect(in_pg_version numeric, in_app_name text, in_version_major integer, in_version_minor integer, in_user_code text, in_user_pwd text, in_client_name text) IS 'Function for open an application connection';


--
-- TOC entry 347 (class 1255 OID 405922)
-- Name: pa_current_company(); Type: FUNCTION; Schema: system; Owner: pa_owner_role
--

CREATE FUNCTION system.pa_current_company() RETURNS integer
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN (
        SELECT company_id 
        FROM system.connection 
        WHERE session_id = pg_backend_pid()
        );
END;
$$;


ALTER FUNCTION system.pa_current_company() OWNER TO pa_owner_role;

--
-- TOC entry 4552 (class 0 OID 0)
-- Dependencies: 347
-- Name: FUNCTION pa_current_company(); Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON FUNCTION system.pa_current_company() IS 'Get current company function';


--
-- TOC entry 348 (class 1255 OID 405923)
-- Name: pa_current_profile(); Type: FUNCTION; Schema: system; Owner: pa_owner_role
--

CREATE FUNCTION system.pa_current_profile() RETURNS character varying
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN (
        SELECT profile_code 
        FROM system.connection 
        WHERE session_id = pg_backend_pid()
        );
END;
$$;


ALTER FUNCTION system.pa_current_profile() OWNER TO pa_owner_role;

--
-- TOC entry 4553 (class 0 OID 0)
-- Dependencies: 348
-- Name: FUNCTION pa_current_profile(); Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON FUNCTION system.pa_current_profile() IS 'Get current profile function';


--
-- TOC entry 346 (class 1255 OID 405921)
-- Name: pa_current_user(); Type: FUNCTION; Schema: system; Owner: pa_owner_role
--

CREATE FUNCTION system.pa_current_user() RETURNS text
    LANGUAGE plpgsql
    AS $$
DECLARE
    cur_user varchar;
BEGIN
    SELECT app_user_code INTO cur_user 
    FROM system.connection 
    WHERE session_id = pg_backend_pid();
    IF cur_user IS NULL THEN
        -- if not connected current user is assumed to be the system administrator, used on installation/upgrade database
        cur_user = system.pa_setting('app_system_user'); 
    END IF;
    RETURN cur_user;
END;
$$;


ALTER FUNCTION system.pa_current_user() OWNER TO pa_owner_role;

--
-- TOC entry 4554 (class 0 OID 0)
-- Dependencies: 346
-- Name: FUNCTION pa_current_user(); Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON FUNCTION system.pa_current_user() IS 'Get current user function';


--
-- TOC entry 359 (class 1255 OID 406100)
-- Name: pa_disconnect(); Type: FUNCTION; Schema: system; Owner: pa_owner_role
--

CREATE FUNCTION system.pa_disconnect() RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
	cur_user varchar(40);
	cur_company int;
BEGIN
	DELETE FROM system.connection 
    WHERE session_id = pg_backend_pid();
END;
$$;


ALTER FUNCTION system.pa_disconnect() OWNER TO pa_owner_role;

--
-- TOC entry 4555 (class 0 OID 0)
-- Dependencies: 359
-- Name: FUNCTION pa_disconnect(); Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON FUNCTION system.pa_disconnect() IS 'Function for close the currrent application connection';


--
-- TOC entry 351 (class 1255 OID 406102)
-- Name: pa_kill_client(integer); Type: FUNCTION; Schema: system; Owner: pa_owner_role
--

CREATE FUNCTION system.pa_kill_client(in_cid integer) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
	DELETE FROM system.connection 
    WHERE session_id = in_cid;
	IF in_cid = (SELECT pg_backend_pid()) THEN
		RAISE 'Can not kill current connection' 
		USING HINT = 'You are trying to kill your current connection and this is not allowed',  ERRCODE = 'PA009';
	END IF;
	IF EXISTS(SELECT pid FROM pg_stat_activity WHERE pid = in_cid) THEN
		PERFORM pg_terminate_backend(in_cid);
	END IF;
END;
$$;


ALTER FUNCTION system.pa_kill_client(in_cid integer) OWNER TO pa_owner_role;

--
-- TOC entry 4556 (class 0 OID 0)
-- Dependencies: 351
-- Name: FUNCTION pa_kill_client(in_cid integer); Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON FUNCTION system.pa_kill_client(in_cid integer) IS 'Function force client exit';


--
-- TOC entry 357 (class 1255 OID 406096)
-- Name: pa_password_change(text, text); Type: FUNCTION; Schema: system; Owner: pa_owner_role
--

CREATE FUNCTION system.pa_password_change(in_user text, in_password text) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
    -- update password
    UPDATE system.app_user
    SET user_password = system.crypt(in_password, system.gen_salt('bf')), password_date = clock_timestamp(), new_password_required = false
    WHERE user_code = in_user; 
END;
$$;


ALTER FUNCTION system.pa_password_change(in_user text, in_password text) OWNER TO pa_owner_role;

--
-- TOC entry 4557 (class 0 OID 0)
-- Dependencies: 357
-- Name: FUNCTION pa_password_change(in_user text, in_password text); Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON FUNCTION system.pa_password_change(in_user text, in_password text) IS 'Function that changes an user password';


--
-- TOC entry 331 (class 1255 OID 405868)
-- Name: pa_setting(text); Type: FUNCTION; Schema: system; Owner: pa_owner_role
--

CREATE FUNCTION system.pa_setting(in_setting text) RETURNS text
    LANGUAGE plpgsql
    AS $$
DECLARE
    out_value text;
BEGIN
    IF NOT EXISTS(  
        SELECT setting 
        FROM system.settings 
        WHERE setting = in_setting
        ) THEN
        RAISE EXCEPTION 'Unknown setting parameter ''%''', in_setting;
    END IF;
    SELECT setting_value INTO out_value 
    FROM system.settings 
    WHERE setting = in_setting;
    RETURN out_value;
END;
$$;


ALTER FUNCTION system.pa_setting(in_setting text) OWNER TO pa_owner_role;

--
-- TOC entry 4558 (class 0 OID 0)
-- Dependencies: 331
-- Name: FUNCTION pa_setting(in_setting text); Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON FUNCTION system.pa_setting(in_setting text) IS 'Function for get a system setting value';


--
-- TOC entry 329 (class 1255 OID 405866)
-- Name: pa_setting_create(character varying, text, text); Type: FUNCTION; Schema: system; Owner: pa_owner_role
--

CREATE FUNCTION system.pa_setting_create(in_setting character varying, in_value text, in_description text) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF EXISTS(  
        SELECT setting 
        FROM system.settings 
        WHERE setting = in_setting
        ) THEN
        RAISE EXCEPTION 'Cannot create ''%s'' setting because it already exists ', in_name;
    END IF;
    INSERT INTO system.settings (
        setting,
        setting_value, 
        description
        ) 
    VALUES (
        in_setting,
        in_value, 
        in_description
        );
END;
$$;


ALTER FUNCTION system.pa_setting_create(in_setting character varying, in_value text, in_description text) OWNER TO pa_owner_role;

--
-- TOC entry 4559 (class 0 OID 0)
-- Dependencies: 329
-- Name: FUNCTION pa_setting_create(in_setting character varying, in_value text, in_description text); Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON FUNCTION system.pa_setting_create(in_setting character varying, in_value text, in_description text) IS 'Function for create a system setting parameter';


--
-- TOC entry 330 (class 1255 OID 405867)
-- Name: pa_setting_set(text, text); Type: FUNCTION; Schema: system; Owner: pa_owner_role
--

CREATE FUNCTION system.pa_setting_set(in_setting text, in_value text) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NOT EXISTS(  
        SELECT setting 
        FROM system.settings 
        WHERE setting = in_setting
        ) THEN
        RAISE EXCEPTION 'Unknown setting parameter ''%''', in_setting;
    END IF;
    UPDATE system.settings 
    SET setting_value = in_value 
    WHERE setting = in_setting;
END;
$$;


ALTER FUNCTION system.pa_setting_set(in_setting text, in_value text) OWNER TO pa_owner_role;

--
-- TOC entry 4560 (class 0 OID 0)
-- Dependencies: 330
-- Name: FUNCTION pa_setting_set(in_setting text, in_value text); Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON FUNCTION system.pa_setting_set(in_setting text, in_value text) IS 'Function for set a system setting value';


--
-- TOC entry 349 (class 1255 OID 405924)
-- Name: update_company_user_date(); Type: FUNCTION; Schema: system; Owner: pa_owner_role
--

CREATE FUNCTION system.update_company_user_date() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    CASE TG_OP
        WHEN 'INSERT' THEN
            NEW.created_at := now();
            NEW.created_by := system.pa_current_user();
            NEW.updated_at := NEW.created_at;
            NEW.updated_by := NEW.created_by;
            NEW.object_version = 0;
            IF EXISTS(
                SELECT column_name 
                FROM information_schema.columns 
                WHERE table_schema = TG_TABLE_SCHEMA 
                    AND table_name = TG_TABLE_NAME 
                    AND column_name = 'company_id'
                ) THEN
                IF NEW.company_id IS Null THEN
                    NEW.company_id = system.pa_current_company();
                END IF;
            END IF;
        WHEN 'UPDATE' THEN
            NEW.updated_by := system.pa_current_user();
            NEW.updated_at := now();
            IF OLD.object_version = 2147483647 THEN -- avoid overflow
            	NEW.object_version = 1;
            ELSE
            	NEW.object_version = OLD.object_version + 1;
            END IF;
            -- On update don't neew to set company_id
    END CASE;
    
    RETURN NEW;
END;
$$;


ALTER FUNCTION system.update_company_user_date() OWNER TO pa_owner_role;

--
-- TOC entry 4561 (class 0 OID 0)
-- Dependencies: 349
-- Name: FUNCTION update_company_user_date(); Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON FUNCTION system.update_company_user_date() IS 'Trigger function that fills user/company in insert/upgrade data ad updates object_version';


--
-- TOC entry 345 (class 1255 OID 405919)
-- Name: update_connection_history(); Type: FUNCTION; Schema: system; Owner: pa_owner_role
--

CREATE FUNCTION system.update_connection_history() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    rec system.connection_history;
BEGIN
    rec.session_id := OLD.session_id;
    rec.login_datetime := OLD.access_date;
    rec.logout_datetime := now();
    rec.db_user_name := OLD.db_user_name;
    rec.app_user_code := OLD.app_user_code;
    rec.client_name := OLD.client_name;
    rec.client_ip := OLD.client_ip;
    rec.client_port := OLD.client_port;
    rec.company_desc := (SELECT OLD.company_id::text || ' ' || left(description, 30) 
                         FROM system.company 
                         WHERE company_id = OLD.company_id);
    rec.profile_code := OLD.profile_code;
    
    INSERT INTO system.connection_history (
        session_id,
        login_datetime,
        logout_datetime,
        db_user_name,
        app_user_code,
        client_name,
        client_ip,
        client_port,
        company_desc,
        profile_code
        )
    VALUES (
        rec.session_id,
        rec.login_datetime,
        rec.logout_datetime,
        rec.db_user_name,
        rec.app_user_code,
        rec.client_name,
        rec.client_ip,
        rec.client_port,
        rec.company_desc,
        rec.profile_code
        );
    -- delelete older records
    IF system.pa_setting('clear_connection_history') IS NOT NULL THEN
        DELETE FROM system.connection_history
        WHERE logout_datetime < current_date - system.pa_setting('clear_connection_history')::int;
    END IF;
    RETURN NULL;
END;
$$;


ALTER FUNCTION system.update_connection_history() OWNER TO pa_owner_role;

--
-- TOC entry 4562 (class 0 OID 0)
-- Dependencies: 345
-- Name: FUNCTION update_connection_history(); Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON FUNCTION system.update_connection_history() IS 'Trigger function that fill commections history table from current connections';


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- TOC entry 266 (class 1259 OID 406597)
-- Name: event; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.event (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    event_id bigint NOT NULL,
    description text NOT NULL,
    start_date timestamp(3) with time zone DEFAULT now() NOT NULL,
    end_date timestamp(3) with time zone DEFAULT now() NOT NULL,
    price_list_id bigint,
    image bytea,
    external_code integer,
    CONSTRAINT event_dates_check CHECK ((end_date >= start_date))
);
ALTER TABLE ONLY company.event ALTER COLUMN created_at SET (pg_attver=25328482056);
ALTER TABLE ONLY company.event ALTER COLUMN created_by SET (pg_attver=25328482056);
ALTER TABLE ONLY company.event ALTER COLUMN updated_at SET (pg_attver=25328482056);
ALTER TABLE ONLY company.event ALTER COLUMN updated_by SET (pg_attver=25328482056);
ALTER TABLE ONLY company.event ALTER COLUMN object_version SET (pg_attver=25328482056);
ALTER TABLE ONLY company.event ALTER COLUMN company_id SET (pg_attver=25328482056);
ALTER TABLE ONLY company.event ALTER COLUMN event_id SET (pg_attver=25328482056);
ALTER TABLE ONLY company.event ALTER COLUMN description SET (pg_attver=25328482056);
ALTER TABLE ONLY company.event ALTER COLUMN start_date SET (pg_attver=25328482056);
ALTER TABLE ONLY company.event ALTER COLUMN end_date SET (pg_attver=25328482056);
ALTER TABLE ONLY company.event ALTER COLUMN price_list_id SET (pg_attver=25328482056);
ALTER TABLE ONLY company.event ALTER COLUMN image SET (pg_attver=25328482056);
ALTER TABLE ONLY company.event ALTER COLUMN external_code SET (pg_attver=25328482056);


ALTER TABLE company.event OWNER TO pa_owner_role;

--
-- TOC entry 4563 (class 0 OID 0)
-- Dependencies: 266
-- Name: TABLE event; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.event IS 'Event definition table';


--
-- TOC entry 276 (class 1259 OID 406883)
-- Name: order_header; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.order_header (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    order_header_id bigint NOT NULL,
    event_id bigint NOT NULL,
    order_date_time timestamp(3) with time zone DEFAULT now() NOT NULL,
    order_number integer NOT NULL,
    order_date date NOT NULL,
    order_time time without time zone NOT NULL,
    stat_order_date date NOT NULL,
    stat_order_day_part character(1) NOT NULL,
    cash_desk text NOT NULL,
    delivery character(1) NOT NULL,
    table_num character varying(10),
    customer_name character varying(60),
    customer_contact character varying(128),
    covers integer,
    total_amount numeric(12,2) DEFAULT 0 NOT NULL,
    discount numeric(12,2) DEFAULT 0 NOT NULL,
    cash numeric(12,2) DEFAULT 0 NOT NULL,
    change numeric(12,2) DEFAULT 0 NOT NULL,
    is_electronic_payment boolean DEFAULT false NOT NULL,
    is_from_web boolean DEFAULT false NOT NULL,
    status character(1) DEFAULT 'A'::bpchar NOT NULL,
    fulfillment_date timestamp(3) with time zone,
    external_code integer,
    CONSTRAINT order_header_day_part_check CHECK ((stat_order_day_part = ANY (ARRAY['L'::bpchar, 'D'::bpchar]))),
    CONSTRAINT order_header_delivery_check CHECK ((delivery = ANY (ARRAY['T'::bpchar, 'A'::bpchar]))),
    CONSTRAINT order_header_status_check CHECK ((status = ANY (ARRAY['A'::bpchar, 'I'::bpchar, 'P'::bpchar])))
);
ALTER TABLE ONLY company.order_header ALTER COLUMN created_at SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN created_by SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN updated_at SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN updated_by SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN object_version SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN company_id SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN order_header_id SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN event_id SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN order_date_time SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN order_number SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN order_date SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN order_time SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN stat_order_date SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN stat_order_day_part SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN cash_desk SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN delivery SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN table_num SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN customer_name SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN customer_contact SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN covers SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN total_amount SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN discount SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN cash SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN change SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN is_electronic_payment SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN is_from_web SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN status SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN fulfillment_date SET (pg_attver=25328901464);
ALTER TABLE ONLY company.order_header ALTER COLUMN external_code SET (pg_attver=25328901464);


ALTER TABLE company.order_header OWNER TO pa_owner_role;

--
-- TOC entry 4564 (class 0 OID 0)
-- Dependencies: 276
-- Name: TABLE order_header; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.order_header IS 'Order headers table';


--
-- TOC entry 286 (class 1259 OID 407092)
-- Name: bi_order_header; Type: VIEW; Schema: company; Owner: pa_owner_role
--

CREATE VIEW company.bi_order_header AS
 SELECT ev.company_id,
    oh.event_id,
    ev.description AS event_description,
    oh.order_number,
    (oh.order_date)::text AS order_date,
    (oh.order_time)::text AS order_time,
    (oh.order_date_time)::text AS order_date_time,
    (oh.fulfillment_date)::text AS fulfillment_date,
    (oh.stat_order_date)::text AS stat_order_date,
    oh.stat_order_day_part,
    oh.cash_desk,
    oh.delivery,
        CASE oh.is_electronic_payment
            WHEN true THEN 'E'::text
            ELSE 'C'::text
        END AS payment,
    oh.is_from_web AS web_order,
    oh.table_num AS table_number,
    oh.customer_name,
    oh.customer_contact,
    oh.covers,
    oh.total_amount,
    oh.discount,
    oh.cash
   FROM (company.order_header oh
     JOIN company.event ev ON ((oh.event_id = ev.event_id)));


ALTER VIEW company.bi_order_header OWNER TO pa_owner_role;

--
-- TOC entry 4565 (class 0 OID 0)
-- Dependencies: 286
-- Name: VIEW bi_order_header; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON VIEW company.bi_order_header IS 'Order header for BI analysis view';


--
-- TOC entry 288 (class 1259 OID 407102)
-- Name: bi_order_header_en; Type: VIEW; Schema: company; Owner: pa_owner_role
--

CREATE VIEW company.bi_order_header_en AS
 SELECT ev.company_id AS "Company ID",
    oh.event_id AS "Event ID",
    ev.description AS "Event description",
    oh.order_number AS "Order number",
    (oh.order_date)::text AS "Order date",
    (oh.order_time)::text AS "Order time",
    (oh.order_date_time)::text AS "Order date time",
    (oh.fulfillment_date)::text AS "Fulfillment date",
    (oh.stat_order_date)::text AS "Stat order date",
    oh.stat_order_day_part AS "Stat L/D",
    oh.cash_desk AS "Cash desk",
    oh.delivery AS "Delivery",
        CASE oh.is_electronic_payment
            WHEN true THEN 'E'::text
            ELSE 'C'::text
        END AS "Payment",
    oh.is_from_web AS "WO",
    oh.table_num AS "Table number",
    oh.customer_name AS "Customer name",
    oh.customer_contact AS "Customer contact",
    oh.covers AS "Covers",
    oh.total_amount AS "Total amount",
    oh.discount AS "Discount",
    oh.cash AS "Cash"
   FROM (company.order_header oh
     JOIN company.event ev ON ((oh.event_id = ev.event_id)));


ALTER VIEW company.bi_order_header_en OWNER TO pa_owner_role;

--
-- TOC entry 4566 (class 0 OID 0)
-- Dependencies: 288
-- Name: VIEW bi_order_header_en; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON VIEW company.bi_order_header_en IS 'Order header for BI analysis view';


--
-- TOC entry 290 (class 1259 OID 407112)
-- Name: bi_order_header_it; Type: VIEW; Schema: company; Owner: pa_owner_role
--

CREATE VIEW company.bi_order_header_it AS
 SELECT ev.company_id AS "ID azienda",
    oh.event_id AS "ID evento",
    ev.description AS "Descrizione evento",
    oh.order_number AS "Numero ordine",
    (oh.order_date)::text AS "Data ordine",
    (oh.order_time)::text AS "Ora ordine",
    (oh.order_date_time)::text AS "Data e ora ordine",
    (oh.fulfillment_date)::text AS "Data evasione",
    (oh.stat_order_date)::text AS "Data ordine stat.",
    oh.stat_order_day_part AS "P/C stat.",
    oh.cash_desk AS "Cassa",
    oh.delivery AS "Consegna",
        CASE oh.is_electronic_payment
            WHEN true THEN 'E'::text
            ELSE 'C'::text
        END AS "Pagamento",
    oh.is_from_web AS "OW",
    oh.table_num AS "Tavolo numero",
    oh.customer_name AS "Nome cliente",
    oh.customer_contact AS "Contatto cliente",
    oh.covers AS "Covers",
    oh.total_amount AS "Importo totale",
    oh.discount AS "Sconto",
    oh.cash AS "Contante"
   FROM (company.order_header oh
     JOIN company.event ev ON ((oh.event_id = ev.event_id)));


ALTER VIEW company.bi_order_header_it OWNER TO pa_owner_role;

--
-- TOC entry 4567 (class 0 OID 0)
-- Dependencies: 290
-- Name: VIEW bi_order_header_it; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON VIEW company.bi_order_header_it IS 'Order header for BI analysis view';


--
-- TOC entry 250 (class 1259 OID 406291)
-- Name: department; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.department (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    department_id bigint NOT NULL,
    description text NOT NULL,
    sorting integer DEFAULT 1 NOT NULL,
    is_obsolete boolean DEFAULT false NOT NULL,
    is_menu_container boolean DEFAULT false NOT NULL,
    is_for_takeaway boolean DEFAULT true NOT NULL,
    external_code integer
);
ALTER TABLE ONLY company.department ALTER COLUMN created_at SET (pg_attver=25327977040);
ALTER TABLE ONLY company.department ALTER COLUMN created_by SET (pg_attver=25327977040);
ALTER TABLE ONLY company.department ALTER COLUMN updated_at SET (pg_attver=25327977040);
ALTER TABLE ONLY company.department ALTER COLUMN updated_by SET (pg_attver=25327977040);
ALTER TABLE ONLY company.department ALTER COLUMN object_version SET (pg_attver=25327977040);
ALTER TABLE ONLY company.department ALTER COLUMN company_id SET (pg_attver=25327977040);
ALTER TABLE ONLY company.department ALTER COLUMN department_id SET (pg_attver=25327977040);
ALTER TABLE ONLY company.department ALTER COLUMN description SET (pg_attver=25327977040);
ALTER TABLE ONLY company.department ALTER COLUMN sorting SET (pg_attver=25327977040);
ALTER TABLE ONLY company.department ALTER COLUMN is_obsolete SET (pg_attver=25327977040);
ALTER TABLE ONLY company.department ALTER COLUMN is_menu_container SET (pg_attver=25327977040);
ALTER TABLE ONLY company.department ALTER COLUMN is_for_takeaway SET (pg_attver=25327977040);
ALTER TABLE ONLY company.department ALTER COLUMN external_code SET (pg_attver=25327977040);


ALTER TABLE company.department OWNER TO pa_owner_role;

--
-- TOC entry 4568 (class 0 OID 0)
-- Dependencies: 250
-- Name: TABLE department; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.department IS 'Departments definition table';


--
-- TOC entry 256 (class 1259 OID 406405)
-- Name: item; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.item (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    item_id bigint NOT NULL,
    item_type character(1) DEFAULT 'I'::bpchar NOT NULL,
    description text NOT NULL,
    customer_description text NOT NULL,
    department_id bigint NOT NULL,
    sorting integer DEFAULT 1 NOT NULL,
    pos_row integer,
    pos_column integer,
    normal_background_color character(7),
    normal_text_color character(7),
    has_variants boolean DEFAULT false NOT NULL,
    has_inventory_control boolean DEFAULT true NOT NULL,
    has_delivered_control boolean DEFAULT false NOT NULL,
    is_kit_part boolean DEFAULT false NOT NULL,
    is_menu_part boolean DEFAULT false NOT NULL,
    is_salable boolean DEFAULT false NOT NULL,
    is_web_available boolean DEFAULT false NOT NULL,
    web_sorting integer DEFAULT 0 NOT NULL,
    is_obsolete boolean DEFAULT false NOT NULL,
    external_code integer,
    CONSTRAINT item_type_check CHECK ((item_type = ANY (ARRAY['I'::bpchar, 'K'::bpchar, 'M'::bpchar])))
);
ALTER TABLE ONLY company.item ALTER COLUMN created_at SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN created_by SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN updated_at SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN updated_by SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN object_version SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN company_id SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN item_id SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN item_type SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN description SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN customer_description SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN department_id SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN sorting SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN pos_row SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN pos_column SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN normal_background_color SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN normal_text_color SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN has_variants SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN has_inventory_control SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN has_delivered_control SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN is_kit_part SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN is_menu_part SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN is_salable SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN is_web_available SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN web_sorting SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN is_obsolete SET (pg_attver=25328189992);
ALTER TABLE ONLY company.item ALTER COLUMN external_code SET (pg_attver=25328189992);


ALTER TABLE company.item OWNER TO pa_owner_role;

--
-- TOC entry 4569 (class 0 OID 0)
-- Dependencies: 256
-- Name: TABLE item; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.item IS 'Item table';


--
-- TOC entry 280 (class 1259 OID 406978)
-- Name: order_line; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.order_line (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    order_line_id bigint NOT NULL,
    order_header_id bigint NOT NULL,
    item_id bigint NOT NULL,
    variants text,
    quantity numeric(12,2) DEFAULT 1 NOT NULL,
    price numeric(12,2) DEFAULT 0 NOT NULL,
    amount numeric(12,2) DEFAULT 0 NOT NULL,
    external_code integer
);
ALTER TABLE ONLY company.order_line ALTER COLUMN created_at SET (pg_attver=25329029784);
ALTER TABLE ONLY company.order_line ALTER COLUMN created_by SET (pg_attver=25329029784);
ALTER TABLE ONLY company.order_line ALTER COLUMN updated_at SET (pg_attver=25329029784);
ALTER TABLE ONLY company.order_line ALTER COLUMN updated_by SET (pg_attver=25329029784);
ALTER TABLE ONLY company.order_line ALTER COLUMN object_version SET (pg_attver=25329029784);
ALTER TABLE ONLY company.order_line ALTER COLUMN company_id SET (pg_attver=25329029784);
ALTER TABLE ONLY company.order_line ALTER COLUMN order_line_id SET (pg_attver=25329029784);
ALTER TABLE ONLY company.order_line ALTER COLUMN order_header_id SET (pg_attver=25329029784);
ALTER TABLE ONLY company.order_line ALTER COLUMN item_id SET (pg_attver=25329029784);
ALTER TABLE ONLY company.order_line ALTER COLUMN variants SET (pg_attver=25329029784);
ALTER TABLE ONLY company.order_line ALTER COLUMN quantity SET (pg_attver=25329029784);
ALTER TABLE ONLY company.order_line ALTER COLUMN price SET (pg_attver=25329029784);
ALTER TABLE ONLY company.order_line ALTER COLUMN amount SET (pg_attver=25329029784);
ALTER TABLE ONLY company.order_line ALTER COLUMN external_code SET (pg_attver=25329029784);


ALTER TABLE company.order_line OWNER TO pa_owner_role;

--
-- TOC entry 4570 (class 0 OID 0)
-- Dependencies: 280
-- Name: TABLE order_line; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.order_line IS 'Order line table';


--
-- TOC entry 262 (class 1259 OID 406536)
-- Name: price_list; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.price_list (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    price_list_id bigint NOT NULL,
    description text NOT NULL,
    external_code integer
);
ALTER TABLE ONLY company.price_list ALTER COLUMN created_at SET (pg_attver=25328391368);
ALTER TABLE ONLY company.price_list ALTER COLUMN created_by SET (pg_attver=25328391368);
ALTER TABLE ONLY company.price_list ALTER COLUMN updated_at SET (pg_attver=25328391368);
ALTER TABLE ONLY company.price_list ALTER COLUMN updated_by SET (pg_attver=25328391368);
ALTER TABLE ONLY company.price_list ALTER COLUMN object_version SET (pg_attver=25328391368);
ALTER TABLE ONLY company.price_list ALTER COLUMN company_id SET (pg_attver=25328391368);
ALTER TABLE ONLY company.price_list ALTER COLUMN price_list_id SET (pg_attver=25328391368);
ALTER TABLE ONLY company.price_list ALTER COLUMN description SET (pg_attver=25328391368);
ALTER TABLE ONLY company.price_list ALTER COLUMN external_code SET (pg_attver=25328391368);


ALTER TABLE company.price_list OWNER TO pa_owner_role;

--
-- TOC entry 4571 (class 0 OID 0)
-- Dependencies: 262
-- Name: TABLE price_list; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.price_list IS 'Price list table';


--
-- TOC entry 264 (class 1259 OID 406559)
-- Name: price_list_item; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.price_list_item (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    price_list_item_id bigint NOT NULL,
    price_list_id bigint NOT NULL,
    item_id bigint NOT NULL,
    price numeric(12,2) DEFAULT 0 NOT NULL,
    external_code integer
);
ALTER TABLE ONLY company.price_list_item ALTER COLUMN created_at SET (pg_attver=25328425696);
ALTER TABLE ONLY company.price_list_item ALTER COLUMN created_by SET (pg_attver=25328425696);
ALTER TABLE ONLY company.price_list_item ALTER COLUMN updated_at SET (pg_attver=25328425696);
ALTER TABLE ONLY company.price_list_item ALTER COLUMN updated_by SET (pg_attver=25328425696);
ALTER TABLE ONLY company.price_list_item ALTER COLUMN object_version SET (pg_attver=25328425696);
ALTER TABLE ONLY company.price_list_item ALTER COLUMN company_id SET (pg_attver=25328425696);
ALTER TABLE ONLY company.price_list_item ALTER COLUMN price_list_item_id SET (pg_attver=25328425696);
ALTER TABLE ONLY company.price_list_item ALTER COLUMN price_list_id SET (pg_attver=25328425696);
ALTER TABLE ONLY company.price_list_item ALTER COLUMN item_id SET (pg_attver=25328425696);
ALTER TABLE ONLY company.price_list_item ALTER COLUMN price SET (pg_attver=25328425696);
ALTER TABLE ONLY company.price_list_item ALTER COLUMN external_code SET (pg_attver=25328425696);


ALTER TABLE company.price_list_item OWNER TO pa_owner_role;

--
-- TOC entry 4572 (class 0 OID 0)
-- Dependencies: 264
-- Name: TABLE price_list_item; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.price_list_item IS 'Price list prices';


--
-- TOC entry 287 (class 1259 OID 407097)
-- Name: bi_order_line; Type: VIEW; Schema: company; Owner: pa_owner_role
--

CREATE VIEW company.bi_order_line AS
 SELECT ev.company_id,
    oh.event_id,
    ev.description AS event_description,
    oh.order_number,
    (oh.order_date)::text AS order_date,
    (oh.order_time)::text AS order_time,
    (oh.stat_order_date)::text AS stat_order_date,
    oh.stat_order_day_part,
    oh.delivery,
        CASE oh.is_electronic_payment
            WHEN true THEN 'E'::text
            ELSE 'C'::text
        END AS payment,
    oh.table_num AS table_number,
    oh.customer_name,
    de.description AS department,
    it.item_type,
    it.description AS item,
    ol.variants,
    (it.description || COALESCE((' '::text || ol.variants), ''::text)) AS item_with_variants,
    ol.quantity,
    ol.price,
    ol.amount
   FROM ((((((company.order_line ol
     JOIN company.order_header oh ON ((ol.order_header_id = oh.order_header_id)))
     JOIN company.event ev ON ((oh.event_id = ev.event_id)))
     JOIN company.item it ON ((ol.item_id = it.item_id)))
     JOIN company.department de ON ((it.department_id = de.department_id)))
     LEFT JOIN company.price_list pr ON ((ev.price_list_id = pr.price_list_id)))
     LEFT JOIN company.price_list_item pri ON (((pr.price_list_id = pri.price_list_id) AND (it.item_id = pri.item_id))));


ALTER VIEW company.bi_order_line OWNER TO pa_owner_role;

--
-- TOC entry 4573 (class 0 OID 0)
-- Dependencies: 287
-- Name: VIEW bi_order_line; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON VIEW company.bi_order_line IS 'Order detail for BI analysis view';


--
-- TOC entry 289 (class 1259 OID 407107)
-- Name: bi_order_line_en; Type: VIEW; Schema: company; Owner: pa_owner_role
--

CREATE VIEW company.bi_order_line_en AS
 SELECT ev.company_id AS "Company ID",
    oh.event_id AS "Event ID",
    ev.description AS "Event description",
    oh.order_number AS "Order number",
    (oh.order_date)::text AS "Order date",
    (oh.order_time)::text AS "Order time",
    (oh.stat_order_date)::text AS "Stat order date",
    oh.stat_order_day_part AS "Stat L/D",
    oh.delivery AS "Delivery",
        CASE oh.is_electronic_payment
            WHEN true THEN 'E'::text
            ELSE 'C'::text
        END AS "Payment",
    oh.table_num AS "Table number",
    oh.customer_name AS "Customer name",
    de.description AS "Department",
    it.item_type AS "Item type",
    it.description AS "Item",
    ol.variants AS "Variants",
    (it.description || COALESCE((' '::text || ol.variants), ''::text)) AS "Item with variants",
    ol.quantity AS "Quantity",
    ol.price AS "Price",
    ol.amount AS "Amount"
   FROM ((((((company.order_line ol
     JOIN company.order_header oh ON ((ol.order_header_id = oh.order_header_id)))
     JOIN company.event ev ON ((oh.event_id = ev.event_id)))
     JOIN company.item it ON ((ol.item_id = it.item_id)))
     JOIN company.department de ON ((it.department_id = de.department_id)))
     LEFT JOIN company.price_list pr ON ((ev.price_list_id = pr.price_list_id)))
     LEFT JOIN company.price_list_item pri ON (((pr.price_list_id = pri.price_list_id) AND (it.item_id = pri.item_id))));


ALTER VIEW company.bi_order_line_en OWNER TO pa_owner_role;

--
-- TOC entry 4574 (class 0 OID 0)
-- Dependencies: 289
-- Name: VIEW bi_order_line_en; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON VIEW company.bi_order_line_en IS 'Order detail for BI analysis view';


--
-- TOC entry 291 (class 1259 OID 407117)
-- Name: bi_order_line_it; Type: VIEW; Schema: company; Owner: pa_owner_role
--

CREATE VIEW company.bi_order_line_it AS
 SELECT ev.company_id AS "ID azienda",
    oh.event_id AS "ID evento",
    ev.description AS "Descrizione evento",
    oh.order_number AS "Numero ordine",
    (oh.order_date)::text AS "Data ordine",
    (oh.order_time)::text AS "Ora ordine",
    (oh.stat_order_date)::text AS "Data ordine stat.",
    oh.stat_order_day_part AS "P/C stat.",
    oh.delivery AS "Consegna",
        CASE oh.is_electronic_payment
            WHEN true THEN 'E'::text
            ELSE 'C'::text
        END AS "Pagamento",
    oh.table_num AS "Tavolo numero",
    oh.customer_name AS "Nome cliente",
    de.description AS "Reparto",
    it.item_type AS "Tipo articolo",
    it.description AS "Articolo",
    ol.variants AS "Varianti",
    (it.description || COALESCE((' '::text || ol.variants), ''::text)) AS "Articolo con varianti",
    ol.quantity AS "Quantità",
    ol.price AS "Prezzo",
    ol.amount AS "Importo"
   FROM ((((((company.order_line ol
     JOIN company.order_header oh ON ((ol.order_header_id = oh.order_header_id)))
     JOIN company.event ev ON ((oh.event_id = ev.event_id)))
     JOIN company.item it ON ((ol.item_id = it.item_id)))
     JOIN company.department de ON ((it.department_id = de.department_id)))
     LEFT JOIN company.price_list pr ON ((ev.price_list_id = pr.price_list_id)))
     LEFT JOIN company.price_list_item pri ON (((pr.price_list_id = pri.price_list_id) AND (it.item_id = pri.item_id))));


ALTER VIEW company.bi_order_line_it OWNER TO pa_owner_role;

--
-- TOC entry 4575 (class 0 OID 0)
-- Dependencies: 291
-- Name: VIEW bi_order_line_it; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON VIEW company.bi_order_line_it IS 'Order detail for BI analysis view';


--
-- TOC entry 246 (class 1259 OID 406238)
-- Name: cash_desk; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.cash_desk (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    cash_desk_id bigint NOT NULL,
    hostname text NOT NULL,
    cash_desk_description text NOT NULL,
    note text,
    external_code integer
);
ALTER TABLE ONLY company.cash_desk ALTER COLUMN created_at SET (pg_attver=25327887576);
ALTER TABLE ONLY company.cash_desk ALTER COLUMN created_by SET (pg_attver=25327887576);
ALTER TABLE ONLY company.cash_desk ALTER COLUMN updated_at SET (pg_attver=25327887576);
ALTER TABLE ONLY company.cash_desk ALTER COLUMN updated_by SET (pg_attver=25327887576);
ALTER TABLE ONLY company.cash_desk ALTER COLUMN object_version SET (pg_attver=25327887576);
ALTER TABLE ONLY company.cash_desk ALTER COLUMN company_id SET (pg_attver=25327887576);
ALTER TABLE ONLY company.cash_desk ALTER COLUMN cash_desk_id SET (pg_attver=25327887576);
ALTER TABLE ONLY company.cash_desk ALTER COLUMN hostname SET (pg_attver=25327887576);
ALTER TABLE ONLY company.cash_desk ALTER COLUMN cash_desk_description SET (pg_attver=25327887576);
ALTER TABLE ONLY company.cash_desk ALTER COLUMN note SET (pg_attver=25327887576);
ALTER TABLE ONLY company.cash_desk ALTER COLUMN external_code SET (pg_attver=25327887576);


ALTER TABLE company.cash_desk OWNER TO pa_owner_role;

--
-- TOC entry 4576 (class 0 OID 0)
-- Dependencies: 246
-- Name: TABLE cash_desk; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.cash_desk IS 'Cash desk definition table';


--
-- TOC entry 245 (class 1259 OID 406237)
-- Name: cash_desk_cash_desk_id_seq; Type: SEQUENCE; Schema: company; Owner: pa_owner_role
--

ALTER TABLE company.cash_desk ALTER COLUMN cash_desk_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME company.cash_desk_cash_desk_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 249 (class 1259 OID 406290)
-- Name: department_department_id_seq; Type: SEQUENCE; Schema: company; Owner: pa_owner_role
--

ALTER TABLE company.department ALTER COLUMN department_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME company.department_department_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 248 (class 1259 OID 406264)
-- Name: escpos_printer; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.escpos_printer (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    escpos_printer_id bigint NOT NULL,
    hostname text,
    name text NOT NULL,
    type character(1) NOT NULL,
    host character varying(25),
    port integer,
    connection_timeout integer,
    id_vendor integer,
    id_product integer,
    usb_timeout integer,
    in_endpoint integer,
    out_endpoint integer,
    note text,
    external_code integer,
    CONSTRAINT escpos_printer_type_check CHECK ((type = ANY (ARRAY['U'::bpchar, 'N'::bpchar])))
);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN created_at SET (pg_attver=25327930136);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN created_by SET (pg_attver=25327930136);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN updated_at SET (pg_attver=25327930136);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN updated_by SET (pg_attver=25327930136);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN object_version SET (pg_attver=25327930136);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN company_id SET (pg_attver=25327930136);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN escpos_printer_id SET (pg_attver=25327930136);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN hostname SET (pg_attver=25327930136);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN name SET (pg_attver=25327930136);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN type SET (pg_attver=25327930136);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN host SET (pg_attver=25327930136);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN port SET (pg_attver=25327930136);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN connection_timeout SET (pg_attver=25327930136);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN id_vendor SET (pg_attver=25327930136);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN id_product SET (pg_attver=25327930136);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN usb_timeout SET (pg_attver=25327930136);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN in_endpoint SET (pg_attver=25327930136);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN out_endpoint SET (pg_attver=25327930136);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN note SET (pg_attver=25327930136);
ALTER TABLE ONLY company.escpos_printer ALTER COLUMN external_code SET (pg_attver=25327930136);


ALTER TABLE company.escpos_printer OWNER TO pa_owner_role;

--
-- TOC entry 4577 (class 0 OID 0)
-- Dependencies: 248
-- Name: TABLE escpos_printer; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.escpos_printer IS 'ESC/POS printer and parameters table';


--
-- TOC entry 247 (class 1259 OID 406263)
-- Name: escpos_printer_escpos_printer_id_seq; Type: SEQUENCE; Schema: company; Owner: pa_owner_role
--

ALTER TABLE company.escpos_printer ALTER COLUMN escpos_printer_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME company.escpos_printer_escpos_printer_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 265 (class 1259 OID 406596)
-- Name: event_event_id_seq; Type: SEQUENCE; Schema: company; Owner: pa_owner_role
--

ALTER TABLE company.event ALTER COLUMN event_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME company.event_event_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 270 (class 1259 OID 406768)
-- Name: inventory; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.inventory (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    inventory_id bigint NOT NULL,
    event_id bigint NOT NULL,
    item_id bigint NOT NULL,
    loaded numeric(12,2) DEFAULT 0 NOT NULL,
    unloaded numeric(12,2) DEFAULT 0 NOT NULL,
    stock numeric(12,2) DEFAULT 0 NOT NULL,
    ordered numeric(12,2) DEFAULT 0 NOT NULL,
    available numeric(12,2) DEFAULT 0 NOT NULL,
    external_code integer
);
ALTER TABLE ONLY company.inventory ALTER COLUMN created_at SET (pg_attver=25328733304);
ALTER TABLE ONLY company.inventory ALTER COLUMN created_by SET (pg_attver=25328733304);
ALTER TABLE ONLY company.inventory ALTER COLUMN updated_at SET (pg_attver=25328733304);
ALTER TABLE ONLY company.inventory ALTER COLUMN updated_by SET (pg_attver=25328733304);
ALTER TABLE ONLY company.inventory ALTER COLUMN object_version SET (pg_attver=25328733304);
ALTER TABLE ONLY company.inventory ALTER COLUMN company_id SET (pg_attver=25328733304);
ALTER TABLE ONLY company.inventory ALTER COLUMN inventory_id SET (pg_attver=25328733304);
ALTER TABLE ONLY company.inventory ALTER COLUMN event_id SET (pg_attver=25328733304);
ALTER TABLE ONLY company.inventory ALTER COLUMN item_id SET (pg_attver=25328733304);
ALTER TABLE ONLY company.inventory ALTER COLUMN loaded SET (pg_attver=25328733304);
ALTER TABLE ONLY company.inventory ALTER COLUMN unloaded SET (pg_attver=25328733304);
ALTER TABLE ONLY company.inventory ALTER COLUMN stock SET (pg_attver=25328733304);
ALTER TABLE ONLY company.inventory ALTER COLUMN ordered SET (pg_attver=25328733304);
ALTER TABLE ONLY company.inventory ALTER COLUMN available SET (pg_attver=25328733304);
ALTER TABLE ONLY company.inventory ALTER COLUMN external_code SET (pg_attver=25328733304);


ALTER TABLE company.inventory OWNER TO pa_owner_role;

--
-- TOC entry 4578 (class 0 OID 0)
-- Dependencies: 270
-- Name: TABLE inventory; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.inventory IS 'Items summary table';


--
-- TOC entry 269 (class 1259 OID 406767)
-- Name: inventory_inventory_id_seq; Type: SEQUENCE; Schema: company; Owner: pa_owner_role
--

ALTER TABLE company.inventory ALTER COLUMN inventory_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME company.inventory_inventory_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 255 (class 1259 OID 406404)
-- Name: item_item_id_seq; Type: SEQUENCE; Schema: company; Owner: pa_owner_role
--

ALTER TABLE company.item ALTER COLUMN item_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME company.item_item_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 260 (class 1259 OID 406498)
-- Name: item_part; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.item_part (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    item_part_id bigint NOT NULL,
    item_type character(1) NOT NULL,
    item_id bigint NOT NULL,
    part_id bigint NOT NULL,
    quantity numeric(12,2) DEFAULT 1 NOT NULL,
    external_code integer,
    CONSTRAINT item_part_item_type_check CHECK ((item_type = ANY (ARRAY['K'::bpchar, 'M'::bpchar])))
);
ALTER TABLE ONLY company.item_part ALTER COLUMN created_at SET (pg_attver=25328323216);
ALTER TABLE ONLY company.item_part ALTER COLUMN created_by SET (pg_attver=25328323216);
ALTER TABLE ONLY company.item_part ALTER COLUMN updated_at SET (pg_attver=25328323216);
ALTER TABLE ONLY company.item_part ALTER COLUMN updated_by SET (pg_attver=25328323216);
ALTER TABLE ONLY company.item_part ALTER COLUMN object_version SET (pg_attver=25328323216);
ALTER TABLE ONLY company.item_part ALTER COLUMN company_id SET (pg_attver=25328323216);
ALTER TABLE ONLY company.item_part ALTER COLUMN item_part_id SET (pg_attver=25328323216);
ALTER TABLE ONLY company.item_part ALTER COLUMN item_type SET (pg_attver=25328323216);
ALTER TABLE ONLY company.item_part ALTER COLUMN item_id SET (pg_attver=25328323216);
ALTER TABLE ONLY company.item_part ALTER COLUMN part_id SET (pg_attver=25328323216);
ALTER TABLE ONLY company.item_part ALTER COLUMN quantity SET (pg_attver=25328323216);
ALTER TABLE ONLY company.item_part ALTER COLUMN external_code SET (pg_attver=25328323216);


ALTER TABLE company.item_part OWNER TO pa_owner_role;

--
-- TOC entry 4579 (class 0 OID 0)
-- Dependencies: 260
-- Name: TABLE item_part; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.item_part IS 'Item part table definition';


--
-- TOC entry 259 (class 1259 OID 406497)
-- Name: item_part_item_part_id_seq; Type: SEQUENCE; Schema: company; Owner: pa_owner_role
--

ALTER TABLE company.item_part ALTER COLUMN item_part_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME company.item_part_item_part_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 258 (class 1259 OID 406465)
-- Name: item_variant; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.item_variant (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    item_variant_id bigint NOT NULL,
    item_id bigint NOT NULL,
    variant_description text NOT NULL,
    sorting integer DEFAULT 1 NOT NULL,
    price_delta numeric(12,2) DEFAULT 0 NOT NULL,
    external_code integer
);
ALTER TABLE ONLY company.item_variant ALTER COLUMN created_at SET (pg_attver=25328272496);
ALTER TABLE ONLY company.item_variant ALTER COLUMN created_by SET (pg_attver=25328272496);
ALTER TABLE ONLY company.item_variant ALTER COLUMN updated_at SET (pg_attver=25328272496);
ALTER TABLE ONLY company.item_variant ALTER COLUMN updated_by SET (pg_attver=25328272496);
ALTER TABLE ONLY company.item_variant ALTER COLUMN object_version SET (pg_attver=25328272496);
ALTER TABLE ONLY company.item_variant ALTER COLUMN company_id SET (pg_attver=25328272496);
ALTER TABLE ONLY company.item_variant ALTER COLUMN item_variant_id SET (pg_attver=25328272496);
ALTER TABLE ONLY company.item_variant ALTER COLUMN item_id SET (pg_attver=25328272496);
ALTER TABLE ONLY company.item_variant ALTER COLUMN variant_description SET (pg_attver=25328272496);
ALTER TABLE ONLY company.item_variant ALTER COLUMN sorting SET (pg_attver=25328272496);
ALTER TABLE ONLY company.item_variant ALTER COLUMN price_delta SET (pg_attver=25328272496);
ALTER TABLE ONLY company.item_variant ALTER COLUMN external_code SET (pg_attver=25328272496);


ALTER TABLE company.item_variant OWNER TO pa_owner_role;

--
-- TOC entry 4580 (class 0 OID 0)
-- Dependencies: 258
-- Name: TABLE item_variant; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.item_variant IS 'Item variation table definition';


--
-- TOC entry 257 (class 1259 OID 406464)
-- Name: item_variant_item_variant_id_seq; Type: SEQUENCE; Schema: company; Owner: pa_owner_role
--

ALTER TABLE company.item_variant ALTER COLUMN item_variant_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME company.item_variant_item_variant_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 274 (class 1259 OID 406846)
-- Name: numbering; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.numbering (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    numbering_id bigint NOT NULL,
    event_id bigint NOT NULL,
    event_date date NOT NULL,
    day_part character(1) NOT NULL,
    current_value integer DEFAULT 0 NOT NULL,
    CONSTRAINT numbering_day_part_check CHECK ((day_part = ANY (ARRAY['L'::bpchar, 'D'::bpchar])))
);
ALTER TABLE ONLY company.numbering ALTER COLUMN created_at SET (pg_attver=25328845664);
ALTER TABLE ONLY company.numbering ALTER COLUMN created_by SET (pg_attver=25328845664);
ALTER TABLE ONLY company.numbering ALTER COLUMN updated_at SET (pg_attver=25328845664);
ALTER TABLE ONLY company.numbering ALTER COLUMN updated_by SET (pg_attver=25328845664);
ALTER TABLE ONLY company.numbering ALTER COLUMN object_version SET (pg_attver=25328845664);
ALTER TABLE ONLY company.numbering ALTER COLUMN company_id SET (pg_attver=25328845664);
ALTER TABLE ONLY company.numbering ALTER COLUMN numbering_id SET (pg_attver=25328845664);
ALTER TABLE ONLY company.numbering ALTER COLUMN event_id SET (pg_attver=25328845664);
ALTER TABLE ONLY company.numbering ALTER COLUMN event_date SET (pg_attver=25328845664);
ALTER TABLE ONLY company.numbering ALTER COLUMN day_part SET (pg_attver=25328845664);
ALTER TABLE ONLY company.numbering ALTER COLUMN current_value SET (pg_attver=25328845664);


ALTER TABLE company.numbering OWNER TO pa_owner_role;

--
-- TOC entry 4581 (class 0 OID 0)
-- Dependencies: 274
-- Name: TABLE numbering; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.numbering IS 'This table stores current numbering for order';


--
-- TOC entry 273 (class 1259 OID 406845)
-- Name: numbering_numbering_id_seq; Type: SEQUENCE; Schema: company; Owner: pa_owner_role
--

ALTER TABLE company.numbering ALTER COLUMN numbering_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME company.numbering_numbering_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 278 (class 1259 OID 406940)
-- Name: order_header_department; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.order_header_department (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    order_header_department_id bigint NOT NULL,
    order_header_id bigint NOT NULL,
    department_id bigint NOT NULL,
    note text,
    other_departments text,
    barcode character varying(64),
    fulfillment_date timestamp(3) with time zone,
    external_code integer
);
ALTER TABLE ONLY company.order_header_department ALTER COLUMN created_at SET (pg_attver=25328976656);
ALTER TABLE ONLY company.order_header_department ALTER COLUMN created_by SET (pg_attver=25328976656);
ALTER TABLE ONLY company.order_header_department ALTER COLUMN updated_at SET (pg_attver=25328976656);
ALTER TABLE ONLY company.order_header_department ALTER COLUMN updated_by SET (pg_attver=25328976656);
ALTER TABLE ONLY company.order_header_department ALTER COLUMN object_version SET (pg_attver=25328976656);
ALTER TABLE ONLY company.order_header_department ALTER COLUMN company_id SET (pg_attver=25328976656);
ALTER TABLE ONLY company.order_header_department ALTER COLUMN order_header_department_id SET (pg_attver=25328976656);
ALTER TABLE ONLY company.order_header_department ALTER COLUMN order_header_id SET (pg_attver=25328976656);
ALTER TABLE ONLY company.order_header_department ALTER COLUMN department_id SET (pg_attver=25328976656);
ALTER TABLE ONLY company.order_header_department ALTER COLUMN note SET (pg_attver=25328976656);
ALTER TABLE ONLY company.order_header_department ALTER COLUMN other_departments SET (pg_attver=25328976656);
ALTER TABLE ONLY company.order_header_department ALTER COLUMN barcode SET (pg_attver=25328976656);
ALTER TABLE ONLY company.order_header_department ALTER COLUMN fulfillment_date SET (pg_attver=25328976656);
ALTER TABLE ONLY company.order_header_department ALTER COLUMN external_code SET (pg_attver=25328976656);


ALTER TABLE company.order_header_department OWNER TO pa_owner_role;

--
-- TOC entry 4582 (class 0 OID 0)
-- Dependencies: 278
-- Name: TABLE order_header_department; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.order_header_department IS 'Order headers department table';


--
-- TOC entry 277 (class 1259 OID 406939)
-- Name: order_header_department_order_header_department_id_seq; Type: SEQUENCE; Schema: company; Owner: pa_owner_role
--

ALTER TABLE company.order_header_department ALTER COLUMN order_header_department_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME company.order_header_department_order_header_department_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 275 (class 1259 OID 406882)
-- Name: order_header_order_header_id_seq; Type: SEQUENCE; Schema: company; Owner: pa_owner_role
--

ALTER TABLE company.order_header ALTER COLUMN order_header_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME company.order_header_order_header_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 282 (class 1259 OID 407021)
-- Name: order_line_department; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.order_line_department (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    order_line_department_id bigint NOT NULL,
    order_header_department_id bigint NOT NULL,
    event_id bigint NOT NULL,
    event_date date NOT NULL,
    day_part character(1) NOT NULL,
    item_id bigint NOT NULL,
    variants text,
    quantity numeric(12,2) DEFAULT 0 NOT NULL,
    ordered_quantity numeric(12,2) DEFAULT 0 NOT NULL,
    delivered_quantity numeric(12,2) DEFAULT 0 NOT NULL,
    external_code integer,
    CONSTRAINT order_line_department_day_part_check CHECK ((day_part = ANY (ARRAY['L'::bpchar, 'D'::bpchar])))
);
ALTER TABLE ONLY company.order_line_department ALTER COLUMN created_at SET (pg_attver=25329106680);
ALTER TABLE ONLY company.order_line_department ALTER COLUMN created_by SET (pg_attver=25329106680);
ALTER TABLE ONLY company.order_line_department ALTER COLUMN updated_at SET (pg_attver=25329106680);
ALTER TABLE ONLY company.order_line_department ALTER COLUMN updated_by SET (pg_attver=25329106680);
ALTER TABLE ONLY company.order_line_department ALTER COLUMN object_version SET (pg_attver=25329106680);
ALTER TABLE ONLY company.order_line_department ALTER COLUMN company_id SET (pg_attver=25329106680);
ALTER TABLE ONLY company.order_line_department ALTER COLUMN order_line_department_id SET (pg_attver=25329106680);
ALTER TABLE ONLY company.order_line_department ALTER COLUMN order_header_department_id SET (pg_attver=25329106680);
ALTER TABLE ONLY company.order_line_department ALTER COLUMN event_id SET (pg_attver=25329106680);
ALTER TABLE ONLY company.order_line_department ALTER COLUMN event_date SET (pg_attver=25329106680);
ALTER TABLE ONLY company.order_line_department ALTER COLUMN day_part SET (pg_attver=25329106680);
ALTER TABLE ONLY company.order_line_department ALTER COLUMN item_id SET (pg_attver=25329106680);
ALTER TABLE ONLY company.order_line_department ALTER COLUMN variants SET (pg_attver=25329106680);
ALTER TABLE ONLY company.order_line_department ALTER COLUMN quantity SET (pg_attver=25329106680);
ALTER TABLE ONLY company.order_line_department ALTER COLUMN ordered_quantity SET (pg_attver=25329106680);
ALTER TABLE ONLY company.order_line_department ALTER COLUMN delivered_quantity SET (pg_attver=25329106680);
ALTER TABLE ONLY company.order_line_department ALTER COLUMN external_code SET (pg_attver=25329106680);


ALTER TABLE company.order_line_department OWNER TO pa_owner_role;

--
-- TOC entry 4583 (class 0 OID 0)
-- Dependencies: 282
-- Name: TABLE order_line_department; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.order_line_department IS 'Order line departments table';


--
-- TOC entry 281 (class 1259 OID 407020)
-- Name: order_line_department_order_line_department_id_seq; Type: SEQUENCE; Schema: company; Owner: pa_owner_role
--

ALTER TABLE company.order_line_department ALTER COLUMN order_line_department_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME company.order_line_department_order_line_department_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 279 (class 1259 OID 406977)
-- Name: order_line_order_line_id_seq; Type: SEQUENCE; Schema: company; Owner: pa_owner_role
--

ALTER TABLE company.order_line ALTER COLUMN order_line_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME company.order_line_order_line_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 252 (class 1259 OID 406326)
-- Name: order_print_settings; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.order_print_settings (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    order_print_settings_id bigint NOT NULL,
    hostname text NOT NULL,
    print_type character(1),
    department_id bigint,
    print_copy boolean DEFAULT false NOT NULL,
    print_method character(1),
    number_of_copies integer DEFAULT 1,
    driver_report character varying(48),
    driver_printer text,
    escpos_report character varying(48),
    escpos_printer bigint,
    external_code integer,
    CONSTRAINT order_print_settings_department_check CHECK (((print_type = 'D'::bpchar) = (department_id IS NOT NULL))),
    CONSTRAINT order_print_settings_print_method_check CHECK ((print_method = ANY (ARRAY['D'::bpchar, 'E'::bpchar]))),
    CONSTRAINT order_print_settings_print_type_check CHECK ((print_type = ANY (ARRAY['C'::bpchar, 'V'::bpchar, 'D'::bpchar])))
);
ALTER TABLE ONLY company.order_print_settings ALTER COLUMN created_at SET (pg_attver=25328029136);
ALTER TABLE ONLY company.order_print_settings ALTER COLUMN created_by SET (pg_attver=25328029136);
ALTER TABLE ONLY company.order_print_settings ALTER COLUMN updated_at SET (pg_attver=25328029136);
ALTER TABLE ONLY company.order_print_settings ALTER COLUMN updated_by SET (pg_attver=25328029136);
ALTER TABLE ONLY company.order_print_settings ALTER COLUMN object_version SET (pg_attver=25328029136);
ALTER TABLE ONLY company.order_print_settings ALTER COLUMN company_id SET (pg_attver=25328029136);
ALTER TABLE ONLY company.order_print_settings ALTER COLUMN order_print_settings_id SET (pg_attver=25328029136);
ALTER TABLE ONLY company.order_print_settings ALTER COLUMN hostname SET (pg_attver=25328029136);
ALTER TABLE ONLY company.order_print_settings ALTER COLUMN print_type SET (pg_attver=25328029136);
ALTER TABLE ONLY company.order_print_settings ALTER COLUMN department_id SET (pg_attver=25328029136);
ALTER TABLE ONLY company.order_print_settings ALTER COLUMN print_copy SET (pg_attver=25328029136);
ALTER TABLE ONLY company.order_print_settings ALTER COLUMN print_method SET (pg_attver=25328029136);
ALTER TABLE ONLY company.order_print_settings ALTER COLUMN number_of_copies SET (pg_attver=25328029136);
ALTER TABLE ONLY company.order_print_settings ALTER COLUMN driver_report SET (pg_attver=25328029136);
ALTER TABLE ONLY company.order_print_settings ALTER COLUMN driver_printer SET (pg_attver=25328029136);
ALTER TABLE ONLY company.order_print_settings ALTER COLUMN escpos_report SET (pg_attver=25328029136);
ALTER TABLE ONLY company.order_print_settings ALTER COLUMN escpos_printer SET (pg_attver=25328029136);
ALTER TABLE ONLY company.order_print_settings ALTER COLUMN external_code SET (pg_attver=25328029136);


ALTER TABLE company.order_print_settings OWNER TO pa_owner_role;

--
-- TOC entry 4584 (class 0 OID 0)
-- Dependencies: 252
-- Name: TABLE order_print_settings; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.order_print_settings IS 'Order print per computer settings table';


--
-- TOC entry 251 (class 1259 OID 406325)
-- Name: order_print_settings_order_print_settings_id_seq; Type: SEQUENCE; Schema: company; Owner: pa_owner_role
--

ALTER TABLE company.order_print_settings ALTER COLUMN order_print_settings_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME company.order_print_settings_order_print_settings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 272 (class 1259 OID 406815)
-- Name: ordered_delivered; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.ordered_delivered (
    company_id integer NOT NULL,
    ordered_delivered_id bigint NOT NULL,
    event_id bigint NOT NULL,
    event_date date,
    day_part character(1),
    item_id bigint NOT NULL,
    ordered numeric(12,2) DEFAULT 0,
    delivered numeric(12,2) DEFAULT 0,
    CONSTRAINT ordered_delivered_day_part_check CHECK ((day_part = ANY (ARRAY['L'::bpchar, 'D'::bpchar])))
);
ALTER TABLE ONLY company.ordered_delivered ALTER COLUMN company_id SET (pg_attver=25328797016);
ALTER TABLE ONLY company.ordered_delivered ALTER COLUMN ordered_delivered_id SET (pg_attver=25328797016);
ALTER TABLE ONLY company.ordered_delivered ALTER COLUMN event_id SET (pg_attver=25328797016);
ALTER TABLE ONLY company.ordered_delivered ALTER COLUMN event_date SET (pg_attver=25328797016);
ALTER TABLE ONLY company.ordered_delivered ALTER COLUMN day_part SET (pg_attver=25328797016);
ALTER TABLE ONLY company.ordered_delivered ALTER COLUMN item_id SET (pg_attver=25328797016);
ALTER TABLE ONLY company.ordered_delivered ALTER COLUMN ordered SET (pg_attver=25328797016);
ALTER TABLE ONLY company.ordered_delivered ALTER COLUMN delivered SET (pg_attver=25328797016);


ALTER TABLE company.ordered_delivered OWNER TO pa_owner_role;

--
-- TOC entry 4585 (class 0 OID 0)
-- Dependencies: 272
-- Name: TABLE ordered_delivered; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.ordered_delivered IS 'Items summary for ordered and delivered report and view';


--
-- TOC entry 271 (class 1259 OID 406814)
-- Name: ordered_delivered_ordered_delivered_id_seq; Type: SEQUENCE; Schema: company; Owner: pa_owner_role
--

ALTER TABLE company.ordered_delivered ALTER COLUMN ordered_delivered_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME company.ordered_delivered_ordered_delivered_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 263 (class 1259 OID 406558)
-- Name: price_list_item_price_list_item_id_seq; Type: SEQUENCE; Schema: company; Owner: pa_owner_role
--

ALTER TABLE company.price_list_item ALTER COLUMN price_list_item_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME company.price_list_item_price_list_item_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 261 (class 1259 OID 406535)
-- Name: price_list_price_list_id_seq; Type: SEQUENCE; Schema: company; Owner: pa_owner_role
--

ALTER TABLE company.price_list ALTER COLUMN price_list_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME company.price_list_price_list_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 254 (class 1259 OID 406368)
-- Name: seat_map; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.seat_map (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    seat_map_id bigint NOT NULL,
    table_code character varying(48) NOT NULL,
    pos_row integer NOT NULL,
    pos_column integer NOT NULL,
    text_color character varying(48) DEFAULT '#000000'::character varying NOT NULL,
    background_color character varying(48) DEFAULT '#6ad59e'::character varying NOT NULL,
    is_unavailable boolean DEFAULT false NOT NULL,
    is_obsolete boolean DEFAULT false NOT NULL,
    external_code integer
);
ALTER TABLE ONLY company.seat_map ALTER COLUMN created_at SET (pg_attver=25328121024);
ALTER TABLE ONLY company.seat_map ALTER COLUMN created_by SET (pg_attver=25328121024);
ALTER TABLE ONLY company.seat_map ALTER COLUMN updated_at SET (pg_attver=25328121024);
ALTER TABLE ONLY company.seat_map ALTER COLUMN updated_by SET (pg_attver=25328121024);
ALTER TABLE ONLY company.seat_map ALTER COLUMN object_version SET (pg_attver=25328121024);
ALTER TABLE ONLY company.seat_map ALTER COLUMN company_id SET (pg_attver=25328121024);
ALTER TABLE ONLY company.seat_map ALTER COLUMN seat_map_id SET (pg_attver=25328121024);
ALTER TABLE ONLY company.seat_map ALTER COLUMN table_code SET (pg_attver=25328121024);
ALTER TABLE ONLY company.seat_map ALTER COLUMN pos_row SET (pg_attver=25328121024);
ALTER TABLE ONLY company.seat_map ALTER COLUMN pos_column SET (pg_attver=25328121024);
ALTER TABLE ONLY company.seat_map ALTER COLUMN text_color SET (pg_attver=25328121024);
ALTER TABLE ONLY company.seat_map ALTER COLUMN background_color SET (pg_attver=25328121024);
ALTER TABLE ONLY company.seat_map ALTER COLUMN is_unavailable SET (pg_attver=25328121024);
ALTER TABLE ONLY company.seat_map ALTER COLUMN is_obsolete SET (pg_attver=25328121024);
ALTER TABLE ONLY company.seat_map ALTER COLUMN external_code SET (pg_attver=25328121024);


ALTER TABLE company.seat_map OWNER TO pa_owner_role;

--
-- TOC entry 4586 (class 0 OID 0)
-- Dependencies: 254
-- Name: TABLE seat_map; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.seat_map IS 'Stand table list and attributes';


--
-- TOC entry 253 (class 1259 OID 406367)
-- Name: seat_map_seat_map_id_seq; Type: SEQUENCE; Schema: company; Owner: pa_owner_role
--

ALTER TABLE company.seat_map ALTER COLUMN seat_map_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME company.seat_map_seat_map_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 268 (class 1259 OID 406659)
-- Name: settings; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.settings (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    normal_background_color character(7) DEFAULT '#4169E1'::bpchar,
    normal_text_color character(7) DEFAULT '#FFFFFF'::bpchar,
    dinner_start_time integer DEFAULT 18 NOT NULL,
    order_number_based_on character(1) DEFAULT 'E'::bpchar NOT NULL,
    menu_description_on_menu_items boolean DEFAULT false NOT NULL,
    order_entry_ui integer DEFAULT 0 NOT NULL,
    warning_background_color character(7) DEFAULT '#FFFF00'::bpchar,
    warning_text_color character(7) DEFAULT '#000000'::bpchar,
    warning_stock_level numeric(12,2) DEFAULT 10 NOT NULL,
    critical_background_color character(7) DEFAULT '#ff0000'::bpchar,
    critical_text_color character(7) DEFAULT '#FFFFFF'::bpchar,
    critical_stock_level numeric(12,2) DEFAULT 5 NOT NULL,
    disabled_background_color character(7) DEFAULT '#D3D3D3'::bpchar,
    disabled_text_color character(7) DEFAULT '#000000'::bpchar,
    default_delivery_type character(1) DEFAULT 'T'::bpchar,
    default_payment_type character(1) DEFAULT 'C'::bpchar,
    order_list_tab_position character(1) DEFAULT 'N'::bpchar NOT NULL,
    order_list_rows integer DEFAULT 4 NOT NULL,
    order_list_columns integer DEFAULT 4 NOT NULL,
    order_list_spacing integer DEFAULT 8 NOT NULL,
    order_list_font_family character varying(100) DEFAULT 'Arial'::character varying NOT NULL,
    order_list_font_size integer DEFAULT 12 NOT NULL,
    max_covers integer DEFAULT 12 NOT NULL,
    automatic_show_variants boolean DEFAULT false NOT NULL,
    always_show_stock_inventory boolean DEFAULT false NOT NULL,
    mandatory_table_number boolean DEFAULT true NOT NULL,
    mandatory_name_for_takeaway boolean DEFAULT true NOT NULL,
    use_table_list boolean DEFAULT true NOT NULL,
    table_list_rows integer DEFAULT 8 NOT NULL,
    table_list_columns integer DEFAULT 8 NOT NULL,
    table_list_spacing integer DEFAULT 8 NOT NULL,
    table_list_font_family character varying(60) DEFAULT 'Arial'::character varying NOT NULL,
    table_list_font_size integer DEFAULT 12 NOT NULL,
    check_inactivity boolean DEFAULT false NOT NULL,
    inactivity_time integer DEFAULT 180 NOT NULL,
    print_customer_copy boolean DEFAULT true NOT NULL,
    print_department_copy boolean DEFAULT true NOT NULL,
    print_cover_copy boolean DEFAULT true NOT NULL,
    manage_order_progress boolean DEFAULT false NOT NULL,
    ordered_delivered_automatic_update boolean DEFAULT false NOT NULL,
    ordered_delivered_update_interval integer DEFAULT 0 NOT NULL,
    inventory_warning_stock_level numeric(12,2) DEFAULT 12 NOT NULL,
    inventory_critical_stock_level numeric(12,2) DEFAULT 4 NOT NULL,
    quantity_decimal_places integer DEFAULT 0 NOT NULL,
    price_decimal_places integer DEFAULT 2 NOT NULL,
    amount_decimal_places integer DEFAULT 2 NOT NULL,
    currency_symbol character varying(3) DEFAULT '€'::character varying NOT NULL,
    CONSTRAINT settings_default_delivery_type_check CHECK ((default_delivery_type = ANY (ARRAY['T'::bpchar, 'A'::bpchar]))),
    CONSTRAINT settings_default_payment_type_check CHECK ((default_payment_type = ANY (ARRAY['C'::bpchar, 'E'::bpchar]))),
    CONSTRAINT settings_order_number_based_on_check CHECK ((order_number_based_on = ANY (ARRAY['E'::bpchar, 'D'::bpchar, 'P'::bpchar]))),
    CONSTRAINT settings_tab_position_check CHECK ((order_list_tab_position = ANY (ARRAY['N'::bpchar, 'S'::bpchar, 'E'::bpchar, 'W'::bpchar])))
);
ALTER TABLE ONLY company.settings ALTER COLUMN created_at SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN created_by SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN updated_at SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN updated_by SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN object_version SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN company_id SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN normal_background_color SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN normal_text_color SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN dinner_start_time SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN order_number_based_on SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN menu_description_on_menu_items SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN order_entry_ui SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN warning_background_color SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN warning_text_color SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN warning_stock_level SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN critical_background_color SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN critical_text_color SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN critical_stock_level SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN disabled_background_color SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN disabled_text_color SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN default_delivery_type SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN default_payment_type SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN order_list_tab_position SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN order_list_rows SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN order_list_columns SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN order_list_spacing SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN order_list_font_family SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN order_list_font_size SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN max_covers SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN automatic_show_variants SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN always_show_stock_inventory SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN mandatory_table_number SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN mandatory_name_for_takeaway SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN use_table_list SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN table_list_rows SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN table_list_columns SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN table_list_spacing SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN table_list_font_family SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN table_list_font_size SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN check_inactivity SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN inactivity_time SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN print_customer_copy SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN print_department_copy SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN print_cover_copy SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN manage_order_progress SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN ordered_delivered_automatic_update SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN ordered_delivered_update_interval SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN inventory_warning_stock_level SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN inventory_critical_stock_level SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN quantity_decimal_places SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN price_decimal_places SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN amount_decimal_places SET (pg_attver=25328574504);
ALTER TABLE ONLY company.settings ALTER COLUMN currency_symbol SET (pg_attver=25328574504);


ALTER TABLE company.settings OWNER TO pa_owner_role;

--
-- TOC entry 4587 (class 0 OID 0)
-- Dependencies: 268
-- Name: TABLE settings; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.settings IS 'Company specific application settings';


--
-- TOC entry 283 (class 1259 OID 407077)
-- Name: vw_item_availability; Type: VIEW; Schema: company; Owner: pa_owner_role
--

CREATE VIEW company.vw_item_availability AS
 SELECT e.company_id,
    e.event_id,
    e.description AS event_description,
    i.department_id,
    d.description AS department_description,
    i.item_type,
    i.item_id,
    i.description AS item_description,
    i.customer_description AS item_customer_description,
    i.is_salable,
    COALESCE(p.price, 0.00) AS price,
    COALESCE(i.pos_row, 0) AS pos_row,
    COALESCE(i.pos_column, 0) AS pos_column,
    i.normal_text_color,
    i.normal_background_color,
    i.has_inventory_control,
    i.has_delivered_control,
    i.has_variants,
    COALESCE(s.available, 0.00) AS available,
    i.is_web_available,
    i.web_sorting,
        CASE i.has_inventory_control
            WHEN (true AND (s.available > (0)::numeric)) THEN true
            WHEN false THEN true
            ELSE false
        END AS is_available
   FROM (((((company.event e
     LEFT JOIN company.item i ON ((e.company_id = i.company_id)))
     JOIN company.department d ON ((i.department_id = d.department_id)))
     LEFT JOIN company.price_list pl ON ((pl.price_list_id = e.price_list_id)))
     LEFT JOIN company.price_list_item p ON (((p.price_list_id = pl.price_list_id) AND (p.item_id = i.item_id))))
     LEFT JOIN ( SELECT s_1.event_id AS event,
            i_1.item_id AS item,
            COALESCE(s_1.available, 0.00) AS available
           FROM (company.item i_1
             LEFT JOIN ( SELECT inventory.event_id,
                    inventory.item_id,
                    inventory.available
                   FROM company.inventory) s_1 ON ((i_1.item_id = s_1.item_id)))
          WHERE (i_1.item_type = 'I'::bpchar)
        UNION
         SELECT t.event,
            i_1.item_id AS item,
            round(min((t.available / ik.quantity)), 2) AS available
           FROM ((company.item i_1
             JOIN company.item_part ik ON ((ik.item_id = i_1.item_id)))
             JOIN ( SELECT s_1.event_id AS event,
                    k.part_id AS item,
                    COALESCE(s_1.available, 0.00) AS available
                   FROM ((company.item_part k
                     JOIN company.item pi ON ((k.part_id = pi.item_id)))
                     LEFT JOIN ( SELECT inventory.event_id,
                            inventory.item_id,
                            inventory.available
                           FROM company.inventory) s_1 ON ((k.part_id = s_1.item_id)))
                  WHERE ((pi.has_inventory_control IS TRUE) AND (pi.is_obsolete IS FALSE))) t ON ((ik.part_id = t.item)))
          WHERE (i_1.item_type = 'K'::bpchar)
          GROUP BY t.event, i_1.item_id
        UNION
         SELECT s_1.event,
            i_1.item_id AS item,
            round(min((s_1.available / im.quantity)), 2) AS available
           FROM ((company.item i_1
             JOIN company.item_part im ON ((i_1.item_id = im.item_id)))
             JOIN ( SELECT s_2.event_id AS event,
                    i_2.item_id AS item,
                    COALESCE(s_2.available, 0.00) AS available
                   FROM (company.item i_2
                     LEFT JOIN ( SELECT inventory.event_id,
                            inventory.item_id,
                            inventory.available
                           FROM company.inventory) s_2 ON ((i_2.item_id = s_2.item_id)))
                  WHERE (i_2.item_type = 'I'::bpchar)
                UNION
                 SELECT t.event,
                    i_2.item_id AS item,
                    round(min((t.available / ik.quantity)), 2) AS available
                   FROM ((company.item i_2
                     JOIN company.item_part ik ON ((ik.item_id = i_2.item_id)))
                     JOIN ( SELECT s_2.event_id AS event,
                            k.part_id AS item,
                            COALESCE(s_2.available, 0.00) AS available
                           FROM ((company.item_part k
                             JOIN company.item pi ON ((k.part_id = pi.item_id)))
                             LEFT JOIN ( SELECT inventory.event_id,
                                    inventory.item_id,
                                    inventory.available
                                   FROM company.inventory) s_2 ON ((k.part_id = s_2.item_id)))
                          WHERE ((pi.has_inventory_control IS TRUE) AND (pi.is_obsolete IS FALSE))) t ON ((ik.part_id = t.item)))
                  WHERE (i_2.item_type = 'K'::bpchar)
                  GROUP BY t.event, i_2.item_id) s_1 ON ((im.part_id = s_1.item)))
          WHERE (i_1.item_type = 'M'::bpchar)
          GROUP BY s_1.event, i_1.item_id) s ON (((e.event_id = s.event) AND (i.item_id = s.item))))
  WHERE (i.is_obsolete IS FALSE);


ALTER VIEW company.vw_item_availability OWNER TO pa_owner_role;

--
-- TOC entry 4588 (class 0 OID 0)
-- Dependencies: 283
-- Name: VIEW vw_item_availability; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON VIEW company.vw_item_availability IS 'Item detail list with availability';


--
-- TOC entry 232 (class 1259 OID 406004)
-- Name: company; Type: TABLE; Schema: system; Owner: pa_owner_role
--

CREATE TABLE system.company (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    description text NOT NULL,
    company_image bytea,
    is_system_object boolean DEFAULT false NOT NULL
);
ALTER TABLE ONLY system.company ALTER COLUMN created_at SET (pg_attver=25327491016);
ALTER TABLE ONLY system.company ALTER COLUMN created_by SET (pg_attver=25327491016);
ALTER TABLE ONLY system.company ALTER COLUMN updated_at SET (pg_attver=25327491016);
ALTER TABLE ONLY system.company ALTER COLUMN updated_by SET (pg_attver=25327491016);
ALTER TABLE ONLY system.company ALTER COLUMN object_version SET (pg_attver=25327491016);
ALTER TABLE ONLY system.company ALTER COLUMN company_id SET (pg_attver=25327491016);
ALTER TABLE ONLY system.company ALTER COLUMN description SET (pg_attver=25327491016);
ALTER TABLE ONLY system.company ALTER COLUMN company_image SET (pg_attver=25327491016);
ALTER TABLE ONLY system.company ALTER COLUMN is_system_object SET (pg_attver=25327491016);


ALTER TABLE system.company OWNER TO pa_owner_role;

--
-- TOC entry 4589 (class 0 OID 0)
-- Dependencies: 232
-- Name: TABLE company; Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON TABLE system.company IS 'pySagra companies table and companies'' settings';


--
-- TOC entry 285 (class 1259 OID 407087)
-- Name: vw_order_status; Type: VIEW; Schema: company; Owner: pa_owner_role
--

CREATE VIEW company.vw_order_status AS
 SELECT oh.company_id,
    c.description AS company_description,
    oh.event_id,
    e.description AS event_description,
    oh.order_header_id,
    oh.order_date_time,
    oh.order_date,
    oh.order_time,
    oh.stat_order_date,
    oh.stat_order_day_part,
    oh.order_number,
    oh.delivery,
    oh.table_num AS table_number,
    oh.customer_name,
    oh.covers,
    oh.status,
    oh.fulfillment_date,
    oh.cash_desk,
    oh.created_by AS user_ins,
    oh.is_from_web AS from_web,
    od.dep1 AS department1,
    od.fulfill1 AS fulfillment1,
    od.dep2 AS department2,
    od.fulfill2 AS fulfillment2,
    od.dep3 AS department3,
    od.fulfill3 AS fulfillment3,
    od.dep4 AS department4,
    od.fulfill4 AS fulfillment4,
    od.dep5 AS department5,
    od.fulfill5 AS fulfillment5,
    od.dep6 AS department6,
    od.fulfill6 AS fulfillment6
   FROM (((company.order_header oh
     JOIN system.company c ON ((oh.company_id = c.company_id)))
     JOIN company.event e ON ((oh.event_id = e.event_id)))
     JOIN ( SELECT i.order_header_id,
            max(
                CASE i.dn
                    WHEN 1 THEN i.department
                    ELSE NULL::text
                END) AS dep1,
            max(
                CASE i.dn
                    WHEN 1 THEN i.fulfillment_date
                    ELSE NULL::timestamp with time zone
                END) AS fulfill1,
            max(
                CASE i.dn
                    WHEN 2 THEN i.department
                    ELSE NULL::text
                END) AS dep2,
            max(
                CASE i.dn
                    WHEN 2 THEN i.fulfillment_date
                    ELSE NULL::timestamp with time zone
                END) AS fulfill2,
            max(
                CASE i.dn
                    WHEN 3 THEN i.department
                    ELSE NULL::text
                END) AS dep3,
            max(
                CASE i.dn
                    WHEN 3 THEN i.fulfillment_date
                    ELSE NULL::timestamp with time zone
                END) AS fulfill3,
            max(
                CASE i.dn
                    WHEN 4 THEN i.department
                    ELSE NULL::text
                END) AS dep4,
            max(
                CASE i.dn
                    WHEN 4 THEN i.fulfillment_date
                    ELSE NULL::timestamp with time zone
                END) AS fulfill4,
            max(
                CASE i.dn
                    WHEN 5 THEN i.department
                    ELSE NULL::text
                END) AS dep5,
            max(
                CASE i.dn
                    WHEN 5 THEN i.fulfillment_date
                    ELSE NULL::timestamp with time zone
                END) AS fulfill5,
            max(
                CASE i.dn
                    WHEN 6 THEN i.department
                    ELSE NULL::text
                END) AS dep6,
            max(
                CASE i.dn
                    WHEN 6 THEN i.fulfillment_date
                    ELSE NULL::timestamp with time zone
                END) AS fulfill6
           FROM ( SELECT ohd.order_header_id,
                    row_number() OVER (PARTITION BY ohd.order_header_id ORDER BY ohd.order_header_id, d.sorting) AS dn,
                    d.description AS department,
                    ohd.fulfillment_date
                   FROM (company.order_header_department ohd
                     JOIN company.department d ON ((ohd.department_id = d.department_id)))) i
          GROUP BY i.order_header_id) od ON ((od.order_header_id = oh.order_header_id)));


ALTER VIEW company.vw_order_status OWNER TO pa_owner_role;

--
-- TOC entry 4590 (class 0 OID 0)
-- Dependencies: 285
-- Name: VIEW vw_order_status; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON VIEW company.vw_order_status IS 'Order status view';


--
-- TOC entry 284 (class 1259 OID 407082)
-- Name: vw_sales_summary; Type: VIEW; Schema: company; Owner: pa_owner_role
--

CREATE VIEW company.vw_sales_summary AS
 SELECT oh.company_id,
    oh.event_id,
    ev.description AS event_description,
    ev.start_date,
    ev.end_date,
    oh.stat_order_date AS order_date,
    count(
        CASE
            WHEN (oh.stat_order_day_part = 'L'::bpchar) THEN oh.order_header_id
            ELSE NULL::bigint
        END) AS num_orders_lunch,
    count(
        CASE
            WHEN (oh.stat_order_day_part = 'D'::bpchar) THEN oh.order_header_id
            ELSE NULL::bigint
        END) AS num_orders_dinner,
    sum(
        CASE
            WHEN (oh.stat_order_day_part = 'L'::bpchar) THEN oh.covers
            ELSE 0
        END) AS num_covers_lunch,
    sum(
        CASE
            WHEN (oh.stat_order_day_part = 'D'::bpchar) THEN oh.covers
            ELSE 0
        END) AS num_covers_dinner,
    sum(
        CASE
            WHEN ((oh.delivery = 'A'::bpchar) AND (oh.stat_order_day_part = 'L'::bpchar)) THEN oh.total_amount
            ELSE (0)::numeric
        END) AS take_away_lunch,
    sum(
        CASE
            WHEN ((oh.delivery = 'A'::bpchar) AND (oh.stat_order_day_part = 'D'::bpchar)) THEN oh.total_amount
            ELSE (0)::numeric
        END) AS take_away_dinner,
    sum(
        CASE
            WHEN ((oh.delivery = 'T'::bpchar) AND (oh.stat_order_day_part = 'L'::bpchar)) THEN oh.total_amount
            ELSE (0)::numeric
        END) AS table_lunch,
    sum(
        CASE
            WHEN ((oh.delivery = 'T'::bpchar) AND (oh.stat_order_day_part = 'D'::bpchar)) THEN oh.total_amount
            ELSE (0)::numeric
        END) AS table_dinner,
    sum(
        CASE
            WHEN (oh.stat_order_day_part = 'L'::bpchar) THEN oh.total_amount
            ELSE (0)::numeric
        END) AS amount_lunch,
    sum(
        CASE
            WHEN (oh.stat_order_day_part = 'D'::bpchar) THEN oh.total_amount
            ELSE (0)::numeric
        END) AS amount_dinner,
    sum(
        CASE
            WHEN (oh.stat_order_day_part = 'L'::bpchar) THEN oh.discount
            ELSE (0)::numeric
        END) AS discount_lunch,
    sum(
        CASE
            WHEN (oh.stat_order_day_part = 'D'::bpchar) THEN oh.discount
            ELSE (0)::numeric
        END) AS discount_dinner,
    sum(
        CASE
            WHEN ((oh.is_electronic_payment IS TRUE) AND (oh.stat_order_day_part = 'L'::bpchar)) THEN (oh.total_amount - oh.discount)
            ELSE (0)::numeric
        END) AS electronic_lunch,
    sum(
        CASE
            WHEN ((oh.is_electronic_payment IS TRUE) AND (oh.stat_order_day_part = 'D'::bpchar)) THEN (oh.total_amount - oh.discount)
            ELSE (0)::numeric
        END) AS electronic_dinner,
    sum(
        CASE
            WHEN ((oh.is_electronic_payment IS FALSE) AND (oh.stat_order_day_part = 'L'::bpchar)) THEN (oh.total_amount - oh.discount)
            ELSE (0)::numeric
        END) AS cash_lunch,
    sum(
        CASE
            WHEN ((oh.is_electronic_payment IS FALSE) AND (oh.stat_order_day_part = 'D'::bpchar)) THEN (oh.total_amount - oh.discount)
            ELSE (0)::numeric
        END) AS cash_dinner,
    sum(
        CASE
            WHEN (oh.stat_order_day_part = 'L'::bpchar) THEN (oh.total_amount - oh.discount)
            ELSE (0)::numeric
        END) AS total_lunch,
    sum(
        CASE
            WHEN (oh.stat_order_day_part = 'D'::bpchar) THEN (oh.total_amount - oh.discount)
            ELSE (0)::numeric
        END) AS total_dinner
   FROM (company.order_header oh
     JOIN company.event ev ON ((oh.event_id = ev.event_id)))
  GROUP BY oh.company_id, oh.event_id, ev.description, ev.start_date, ev.end_date, oh.stat_order_date
  ORDER BY oh.company_id, ev.description, oh.stat_order_date;


ALTER VIEW company.vw_sales_summary OWNER TO pa_owner_role;

--
-- TOC entry 4591 (class 0 OID 0)
-- Dependencies: 284
-- Name: VIEW vw_sales_summary; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON VIEW company.vw_sales_summary IS 'Sales summary view';


--
-- TOC entry 267 (class 1259 OID 406633)
-- Name: web_order_server; Type: TABLE; Schema: company; Owner: pa_owner_role
--

CREATE TABLE company.web_order_server (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    company_id integer NOT NULL,
    server_address text NOT NULL,
    port_number integer DEFAULT 21 NOT NULL,
    encoding_type character varying(12) DEFAULT 'utf-8'::character varying NOT NULL,
    user_name character varying(256) NOT NULL,
    user_password character varying(256),
    file_name text NOT NULL
);
ALTER TABLE ONLY company.web_order_server ALTER COLUMN created_at SET (pg_attver=25328539344);
ALTER TABLE ONLY company.web_order_server ALTER COLUMN created_by SET (pg_attver=25328539344);
ALTER TABLE ONLY company.web_order_server ALTER COLUMN updated_at SET (pg_attver=25328539344);
ALTER TABLE ONLY company.web_order_server ALTER COLUMN updated_by SET (pg_attver=25328539344);
ALTER TABLE ONLY company.web_order_server ALTER COLUMN object_version SET (pg_attver=25328539344);
ALTER TABLE ONLY company.web_order_server ALTER COLUMN company_id SET (pg_attver=25328539344);
ALTER TABLE ONLY company.web_order_server ALTER COLUMN server_address SET (pg_attver=25328539344);
ALTER TABLE ONLY company.web_order_server ALTER COLUMN port_number SET (pg_attver=25328539344);
ALTER TABLE ONLY company.web_order_server ALTER COLUMN encoding_type SET (pg_attver=25328539344);
ALTER TABLE ONLY company.web_order_server ALTER COLUMN user_name SET (pg_attver=25328539344);
ALTER TABLE ONLY company.web_order_server ALTER COLUMN user_password SET (pg_attver=25328539344);
ALTER TABLE ONLY company.web_order_server ALTER COLUMN file_name SET (pg_attver=25328539344);


ALTER TABLE company.web_order_server OWNER TO pa_owner_role;

--
-- TOC entry 4592 (class 0 OID 0)
-- Dependencies: 267
-- Name: TABLE web_order_server; Type: COMMENT; Schema: company; Owner: pa_owner_role
--

COMMENT ON TABLE company.web_order_server IS 'Web order server parameters';


--
-- TOC entry 238 (class 1259 OID 406130)
-- Name: adaptation; Type: TABLE; Schema: system; Owner: pa_owner_role
--

CREATE TABLE system.adaptation (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    adaptation_id bigint NOT NULL,
    type character(1) NOT NULL,
    class character varying(48) NOT NULL,
    description text NOT NULL,
    class_sorting integer DEFAULT 0 NOT NULL,
    is_default_for_class boolean DEFAULT false NOT NULL,
    report_id bigint,
    row_count_limit integer,
    is_system_object boolean DEFAULT false NOT NULL,
    CONSTRAINT adaptation_type_check CHECK ((type = ANY (ARRAY['I'::bpchar, 'S'::bpchar, 'R'::bpchar])))
);
ALTER TABLE ONLY system.adaptation ALTER COLUMN created_at SET (pg_attver=25327689424);
ALTER TABLE ONLY system.adaptation ALTER COLUMN created_by SET (pg_attver=25327689424);
ALTER TABLE ONLY system.adaptation ALTER COLUMN updated_at SET (pg_attver=25327689424);
ALTER TABLE ONLY system.adaptation ALTER COLUMN updated_by SET (pg_attver=25327689424);
ALTER TABLE ONLY system.adaptation ALTER COLUMN object_version SET (pg_attver=25327689424);
ALTER TABLE ONLY system.adaptation ALTER COLUMN adaptation_id SET (pg_attver=25327689424);
ALTER TABLE ONLY system.adaptation ALTER COLUMN type SET (pg_attver=25327689424);
ALTER TABLE ONLY system.adaptation ALTER COLUMN class SET (pg_attver=25327689424);
ALTER TABLE ONLY system.adaptation ALTER COLUMN description SET (pg_attver=25327689424);
ALTER TABLE ONLY system.adaptation ALTER COLUMN class_sorting SET (pg_attver=25327689424);
ALTER TABLE ONLY system.adaptation ALTER COLUMN is_default_for_class SET (pg_attver=25327689424);
ALTER TABLE ONLY system.adaptation ALTER COLUMN report_id SET (pg_attver=25327689424);
ALTER TABLE ONLY system.adaptation ALTER COLUMN row_count_limit SET (pg_attver=25327689424);
ALTER TABLE ONLY system.adaptation ALTER COLUMN is_system_object SET (pg_attver=25327689424);


ALTER TABLE system.adaptation OWNER TO pa_owner_role;

--
-- TOC entry 4593 (class 0 OID 0)
-- Dependencies: 238
-- Name: TABLE adaptation; Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON TABLE system.adaptation IS 'Itemview, sortfilter and report adaptations';


--
-- TOC entry 237 (class 1259 OID 406129)
-- Name: adaptation_adaptation_id_seq; Type: SEQUENCE; Schema: system; Owner: pa_owner_role
--

ALTER TABLE system.adaptation ALTER COLUMN adaptation_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME system.adaptation_adaptation_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 240 (class 1259 OID 406157)
-- Name: adaptation_settings; Type: TABLE; Schema: system; Owner: pa_owner_role
--

CREATE TABLE system.adaptation_settings (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    adaptation_settings_id bigint NOT NULL,
    adaptation_id bigint,
    column_number integer,
    sorting integer,
    is_visible boolean,
    size integer,
    element_type character(1),
    layout_row integer,
    field_name text,
    negate_state boolean,
    operator_sql text,
    widget_value text,
    CONSTRAINT adaptation_settings_element_type_check CHECK ((element_type = ANY (ARRAY['P'::bpchar, 'F'::bpchar, 'S'::bpchar])))
);
ALTER TABLE ONLY system.adaptation_settings ALTER COLUMN created_at SET (pg_attver=25327729568);
ALTER TABLE ONLY system.adaptation_settings ALTER COLUMN created_by SET (pg_attver=25327729568);
ALTER TABLE ONLY system.adaptation_settings ALTER COLUMN updated_at SET (pg_attver=25327729568);
ALTER TABLE ONLY system.adaptation_settings ALTER COLUMN updated_by SET (pg_attver=25327729568);
ALTER TABLE ONLY system.adaptation_settings ALTER COLUMN object_version SET (pg_attver=25327729568);
ALTER TABLE ONLY system.adaptation_settings ALTER COLUMN adaptation_settings_id SET (pg_attver=25327729568);
ALTER TABLE ONLY system.adaptation_settings ALTER COLUMN adaptation_id SET (pg_attver=25327729568);
ALTER TABLE ONLY system.adaptation_settings ALTER COLUMN column_number SET (pg_attver=25327729568);
ALTER TABLE ONLY system.adaptation_settings ALTER COLUMN sorting SET (pg_attver=25327729568);
ALTER TABLE ONLY system.adaptation_settings ALTER COLUMN is_visible SET (pg_attver=25327729568);
ALTER TABLE ONLY system.adaptation_settings ALTER COLUMN size SET (pg_attver=25327729568);
ALTER TABLE ONLY system.adaptation_settings ALTER COLUMN element_type SET (pg_attver=25327729568);
ALTER TABLE ONLY system.adaptation_settings ALTER COLUMN layout_row SET (pg_attver=25327729568);
ALTER TABLE ONLY system.adaptation_settings ALTER COLUMN field_name SET (pg_attver=25327729568);
ALTER TABLE ONLY system.adaptation_settings ALTER COLUMN negate_state SET (pg_attver=25327729568);
ALTER TABLE ONLY system.adaptation_settings ALTER COLUMN operator_sql SET (pg_attver=25327729568);
ALTER TABLE ONLY system.adaptation_settings ALTER COLUMN widget_value SET (pg_attver=25327729568);


ALTER TABLE system.adaptation_settings OWNER TO pa_owner_role;

--
-- TOC entry 4594 (class 0 OID 0)
-- Dependencies: 240
-- Name: TABLE adaptation_settings; Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON TABLE system.adaptation_settings IS 'Adaptation customizations settings';


--
-- TOC entry 239 (class 1259 OID 406156)
-- Name: adaptation_settings_adaptation_settings_id_seq; Type: SEQUENCE; Schema: system; Owner: pa_owner_role
--

ALTER TABLE system.adaptation_settings ALTER COLUMN adaptation_settings_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME system.adaptation_settings_adaptation_settings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 242 (class 1259 OID 406178)
-- Name: adaptation_user_default; Type: TABLE; Schema: system; Owner: pa_owner_role
--

CREATE TABLE system.adaptation_user_default (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    adaptation_user_default_id bigint NOT NULL,
    type character(1) NOT NULL,
    class character varying(48) NOT NULL,
    app_user_code character varying(48),
    adaptation_id integer,
    CONSTRAINT adaptation_user_default_type_check CHECK ((type = ANY (ARRAY['I'::bpchar, 'S'::bpchar, 'R'::bpchar])))
);
ALTER TABLE ONLY system.adaptation_user_default ALTER COLUMN created_at SET (pg_attver=25327772040);
ALTER TABLE ONLY system.adaptation_user_default ALTER COLUMN created_by SET (pg_attver=25327772040);
ALTER TABLE ONLY system.adaptation_user_default ALTER COLUMN updated_at SET (pg_attver=25327772040);
ALTER TABLE ONLY system.adaptation_user_default ALTER COLUMN updated_by SET (pg_attver=25327772040);
ALTER TABLE ONLY system.adaptation_user_default ALTER COLUMN object_version SET (pg_attver=25327772040);
ALTER TABLE ONLY system.adaptation_user_default ALTER COLUMN adaptation_user_default_id SET (pg_attver=25327772040);
ALTER TABLE ONLY system.adaptation_user_default ALTER COLUMN type SET (pg_attver=25327772040);
ALTER TABLE ONLY system.adaptation_user_default ALTER COLUMN class SET (pg_attver=25327772040);
ALTER TABLE ONLY system.adaptation_user_default ALTER COLUMN app_user_code SET (pg_attver=25327772040);
ALTER TABLE ONLY system.adaptation_user_default ALTER COLUMN adaptation_id SET (pg_attver=25327772040);


ALTER TABLE system.adaptation_user_default OWNER TO pa_owner_role;

--
-- TOC entry 4595 (class 0 OID 0)
-- Dependencies: 242
-- Name: TABLE adaptation_user_default; Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON TABLE system.adaptation_user_default IS 'Adaptation default for user';


--
-- TOC entry 241 (class 1259 OID 406177)
-- Name: adaptation_user_default_adaptation_user_default_id_seq; Type: SEQUENCE; Schema: system; Owner: pa_owner_role
--

ALTER TABLE system.adaptation_user_default ALTER COLUMN adaptation_user_default_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME system.adaptation_user_default_adaptation_user_default_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 233 (class 1259 OID 406023)
-- Name: app_user; Type: TABLE; Schema: system; Owner: pa_owner_role
--

CREATE TABLE system.app_user (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    user_code character varying(48) NOT NULL,
    description text NOT NULL,
    user_image bytea,
    user_password character varying(256) NOT NULL,
    password_date timestamp(3) with time zone DEFAULT clock_timestamp(),
    new_password_required boolean DEFAULT false NOT NULL,
    is_admin boolean DEFAULT false NOT NULL,
    is_system_object boolean DEFAULT false NOT NULL,
    can_edit_views boolean DEFAULT false NOT NULL,
    can_edit_sortfilters boolean DEFAULT false NOT NULL,
    can_edit_reports boolean DEFAULT false NOT NULL,
    l10n character(5) NOT NULL,
    last_company integer,
    last_company_desc text,
    last_login timestamp(3) with time zone,
    style_theme character varying(48),
    color_scheme character(1),
    icon_theme character varying(48),
    font_family character varying(60),
    font_size integer,
    tool_button_style character(1),
    tab_position character(1)
);
ALTER TABLE ONLY system.app_user ALTER COLUMN created_at SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN created_by SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN updated_at SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN updated_by SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN object_version SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN user_code SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN description SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN user_image SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN user_password SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN password_date SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN new_password_required SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN is_admin SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN is_system_object SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN can_edit_views SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN can_edit_sortfilters SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN can_edit_reports SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN l10n SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN last_company SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN last_company_desc SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN last_login SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN style_theme SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN color_scheme SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN icon_theme SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN font_family SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN font_size SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN tool_button_style SET (pg_attver=25327525144);
ALTER TABLE ONLY system.app_user ALTER COLUMN tab_position SET (pg_attver=25327525144);


ALTER TABLE system.app_user OWNER TO pa_owner_role;

--
-- TOC entry 4596 (class 0 OID 0)
-- Dependencies: 233
-- Name: TABLE app_user; Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON TABLE system.app_user IS 'pySagra user table';


--
-- TOC entry 234 (class 1259 OID 406053)
-- Name: app_user_company; Type: TABLE; Schema: system; Owner: pa_owner_role
--

CREATE TABLE system.app_user_company (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    app_user_code character varying(48) NOT NULL,
    company_id integer NOT NULL,
    profile_code character varying(48) NOT NULL,
    menu_code character varying(48) NOT NULL,
    toolbar_code character varying(48) NOT NULL
);
ALTER TABLE ONLY system.app_user_company ALTER COLUMN created_at SET (pg_attver=25327567864);
ALTER TABLE ONLY system.app_user_company ALTER COLUMN created_by SET (pg_attver=25327567864);
ALTER TABLE ONLY system.app_user_company ALTER COLUMN updated_at SET (pg_attver=25327567864);
ALTER TABLE ONLY system.app_user_company ALTER COLUMN updated_by SET (pg_attver=25327567864);
ALTER TABLE ONLY system.app_user_company ALTER COLUMN object_version SET (pg_attver=25327567864);
ALTER TABLE ONLY system.app_user_company ALTER COLUMN app_user_code SET (pg_attver=25327567864);
ALTER TABLE ONLY system.app_user_company ALTER COLUMN company_id SET (pg_attver=25327567864);
ALTER TABLE ONLY system.app_user_company ALTER COLUMN profile_code SET (pg_attver=25327567864);
ALTER TABLE ONLY system.app_user_company ALTER COLUMN menu_code SET (pg_attver=25327567864);
ALTER TABLE ONLY system.app_user_company ALTER COLUMN toolbar_code SET (pg_attver=25327567864);


ALTER TABLE system.app_user_company OWNER TO pa_owner_role;

--
-- TOC entry 4597 (class 0 OID 0)
-- Dependencies: 234
-- Name: TABLE app_user_company; Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON TABLE system.app_user_company IS 'pySagra user''s profile/menu/toolbar for each company';


--
-- TOC entry 225 (class 1259 OID 405884)
-- Name: connection; Type: TABLE; Schema: system; Owner: pa_owner_role
--

CREATE TABLE system.connection (
    session_id integer DEFAULT pg_backend_pid() NOT NULL,
    access_date timestamp(3) with time zone DEFAULT now() NOT NULL,
    db_user_name character varying(48) DEFAULT CURRENT_USER NOT NULL,
    app_user_code character varying(48) NOT NULL,
    client_name character varying(48) NOT NULL,
    client_ip inet DEFAULT inet_client_addr() NOT NULL,
    client_port integer DEFAULT inet_client_port() NOT NULL,
    company_id integer,
    profile_code character varying(48)
);
ALTER TABLE ONLY system.connection ALTER COLUMN session_id SET (pg_attver=25327292744);
ALTER TABLE ONLY system.connection ALTER COLUMN access_date SET (pg_attver=25327292744);
ALTER TABLE ONLY system.connection ALTER COLUMN db_user_name SET (pg_attver=25327292744);
ALTER TABLE ONLY system.connection ALTER COLUMN app_user_code SET (pg_attver=25327292744);
ALTER TABLE ONLY system.connection ALTER COLUMN client_name SET (pg_attver=25327292744);
ALTER TABLE ONLY system.connection ALTER COLUMN client_ip SET (pg_attver=25327292744);
ALTER TABLE ONLY system.connection ALTER COLUMN client_port SET (pg_attver=25327292744);
ALTER TABLE ONLY system.connection ALTER COLUMN company_id SET (pg_attver=25327292744);
ALTER TABLE ONLY system.connection ALTER COLUMN profile_code SET (pg_attver=25327292744);


ALTER TABLE system.connection OWNER TO pa_owner_role;

--
-- TOC entry 4598 (class 0 OID 0)
-- Dependencies: 225
-- Name: TABLE connection; Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON TABLE system.connection IS 'Current application connections';


--
-- TOC entry 227 (class 1259 OID 405904)
-- Name: connection_history; Type: TABLE; Schema: system; Owner: pa_owner_role
--

CREATE TABLE system.connection_history (
    history_id bigint NOT NULL,
    session_id integer NOT NULL,
    login_datetime timestamp(3) with time zone NOT NULL,
    logout_datetime timestamp(3) with time zone,
    db_user_name character varying(48) NOT NULL,
    app_user_code character varying(48) NOT NULL,
    client_name character varying(48) NOT NULL,
    client_ip inet NOT NULL,
    client_port integer NOT NULL,
    company_desc text,
    profile_code character varying(48)
);
ALTER TABLE ONLY system.connection_history ALTER COLUMN history_id SET (pg_attver=25327322056);
ALTER TABLE ONLY system.connection_history ALTER COLUMN session_id SET (pg_attver=25327322056);
ALTER TABLE ONLY system.connection_history ALTER COLUMN login_datetime SET (pg_attver=25327322056);
ALTER TABLE ONLY system.connection_history ALTER COLUMN logout_datetime SET (pg_attver=25327322056);
ALTER TABLE ONLY system.connection_history ALTER COLUMN db_user_name SET (pg_attver=25327322056);
ALTER TABLE ONLY system.connection_history ALTER COLUMN app_user_code SET (pg_attver=25327322056);
ALTER TABLE ONLY system.connection_history ALTER COLUMN client_name SET (pg_attver=25327322056);
ALTER TABLE ONLY system.connection_history ALTER COLUMN client_ip SET (pg_attver=25327322056);
ALTER TABLE ONLY system.connection_history ALTER COLUMN client_port SET (pg_attver=25327322056);
ALTER TABLE ONLY system.connection_history ALTER COLUMN company_desc SET (pg_attver=25327322056);
ALTER TABLE ONLY system.connection_history ALTER COLUMN profile_code SET (pg_attver=25327322056);


ALTER TABLE system.connection_history OWNER TO pa_owner_role;

--
-- TOC entry 4599 (class 0 OID 0)
-- Dependencies: 227
-- Name: TABLE connection_history; Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON TABLE system.connection_history IS 'Connections history updated on connection exit';


--
-- TOC entry 226 (class 1259 OID 405903)
-- Name: connection_history_history_id_seq; Type: SEQUENCE; Schema: system; Owner: pa_owner_role
--

ALTER TABLE system.connection_history ALTER COLUMN history_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME system.connection_history_history_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 230 (class 1259 OID 405968)
-- Name: menu_toolbar; Type: TABLE; Schema: system; Owner: pa_owner_role
--

CREATE TABLE system.menu_toolbar (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    type character(1) NOT NULL,
    code character varying(48) NOT NULL,
    description text,
    is_system_object boolean DEFAULT false NOT NULL,
    CONSTRAINT menu_toolbar_type_check CHECK ((type = ANY (ARRAY['M'::bpchar, 'T'::bpchar])))
);
ALTER TABLE ONLY system.menu_toolbar ALTER COLUMN created_at SET (pg_attver=25327422432);
ALTER TABLE ONLY system.menu_toolbar ALTER COLUMN created_by SET (pg_attver=25327422432);
ALTER TABLE ONLY system.menu_toolbar ALTER COLUMN updated_at SET (pg_attver=25327422432);
ALTER TABLE ONLY system.menu_toolbar ALTER COLUMN updated_by SET (pg_attver=25327422432);
ALTER TABLE ONLY system.menu_toolbar ALTER COLUMN object_version SET (pg_attver=25327422432);
ALTER TABLE ONLY system.menu_toolbar ALTER COLUMN type SET (pg_attver=25327422432);
ALTER TABLE ONLY system.menu_toolbar ALTER COLUMN code SET (pg_attver=25327422432);
ALTER TABLE ONLY system.menu_toolbar ALTER COLUMN description SET (pg_attver=25327422432);
ALTER TABLE ONLY system.menu_toolbar ALTER COLUMN is_system_object SET (pg_attver=25327422432);


ALTER TABLE system.menu_toolbar OWNER TO pa_owner_role;

--
-- TOC entry 4600 (class 0 OID 0)
-- Dependencies: 230
-- Name: TABLE menu_toolbar; Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON TABLE system.menu_toolbar IS 'Menu and toolbar class definition';


--
-- TOC entry 231 (class 1259 OID 405986)
-- Name: menu_toolbar_item; Type: TABLE; Schema: system; Owner: pa_owner_role
--

CREATE TABLE system.menu_toolbar_item (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    parent character varying(48) NOT NULL,
    child character varying(48) NOT NULL,
    description text,
    sorting integer NOT NULL,
    node_type character(1) NOT NULL,
    action_code character varying(48),
    CONSTRAINT menu_item_node_type_check CHECK ((node_type = ANY (ARRAY['A'::bpchar, 'M'::bpchar, 'S'::bpchar, 'T'::bpchar, 'W'::bpchar])))
);
ALTER TABLE ONLY system.menu_toolbar_item ALTER COLUMN created_at SET (pg_attver=25327453640);
ALTER TABLE ONLY system.menu_toolbar_item ALTER COLUMN created_by SET (pg_attver=25327453640);
ALTER TABLE ONLY system.menu_toolbar_item ALTER COLUMN updated_at SET (pg_attver=25327453640);
ALTER TABLE ONLY system.menu_toolbar_item ALTER COLUMN updated_by SET (pg_attver=25327453640);
ALTER TABLE ONLY system.menu_toolbar_item ALTER COLUMN object_version SET (pg_attver=25327453640);
ALTER TABLE ONLY system.menu_toolbar_item ALTER COLUMN parent SET (pg_attver=25327453640);
ALTER TABLE ONLY system.menu_toolbar_item ALTER COLUMN child SET (pg_attver=25327453640);
ALTER TABLE ONLY system.menu_toolbar_item ALTER COLUMN description SET (pg_attver=25327453640);
ALTER TABLE ONLY system.menu_toolbar_item ALTER COLUMN sorting SET (pg_attver=25327453640);
ALTER TABLE ONLY system.menu_toolbar_item ALTER COLUMN node_type SET (pg_attver=25327453640);
ALTER TABLE ONLY system.menu_toolbar_item ALTER COLUMN action_code SET (pg_attver=25327453640);


ALTER TABLE system.menu_toolbar_item OWNER TO pa_owner_role;

--
-- TOC entry 4601 (class 0 OID 0)
-- Dependencies: 231
-- Name: TABLE menu_toolbar_item; Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON TABLE system.menu_toolbar_item IS 'Menu and toolbar structure';


--
-- TOC entry 228 (class 1259 OID 405925)
-- Name: profile; Type: TABLE; Schema: system; Owner: pa_owner_role
--

CREATE TABLE system.profile (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    profile_code character varying(48) NOT NULL,
    description text NOT NULL,
    is_system_object boolean DEFAULT false NOT NULL
);
ALTER TABLE ONLY system.profile ALTER COLUMN created_at SET (pg_attver=25327362128);
ALTER TABLE ONLY system.profile ALTER COLUMN created_by SET (pg_attver=25327362128);
ALTER TABLE ONLY system.profile ALTER COLUMN updated_at SET (pg_attver=25327362128);
ALTER TABLE ONLY system.profile ALTER COLUMN updated_by SET (pg_attver=25327362128);
ALTER TABLE ONLY system.profile ALTER COLUMN object_version SET (pg_attver=25327362128);
ALTER TABLE ONLY system.profile ALTER COLUMN profile_code SET (pg_attver=25327362128);
ALTER TABLE ONLY system.profile ALTER COLUMN description SET (pg_attver=25327362128);
ALTER TABLE ONLY system.profile ALTER COLUMN is_system_object SET (pg_attver=25327362128);


ALTER TABLE system.profile OWNER TO pa_owner_role;

--
-- TOC entry 4602 (class 0 OID 0)
-- Dependencies: 228
-- Name: TABLE profile; Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON TABLE system.profile IS 'pySagra profiles table';


--
-- TOC entry 229 (class 1259 OID 405942)
-- Name: profile_action; Type: TABLE; Schema: system; Owner: pa_owner_role
--

CREATE TABLE system.profile_action (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    profile_code character varying(48) NOT NULL,
    action_code character varying(48) NOT NULL,
    read boolean DEFAULT true NOT NULL,
    write boolean DEFAULT true NOT NULL,
    execute boolean DEFAULT true NOT NULL
);
ALTER TABLE ONLY system.profile_action ALTER COLUMN created_at SET (pg_attver=25327385968);
ALTER TABLE ONLY system.profile_action ALTER COLUMN created_by SET (pg_attver=25327385968);
ALTER TABLE ONLY system.profile_action ALTER COLUMN updated_at SET (pg_attver=25327385968);
ALTER TABLE ONLY system.profile_action ALTER COLUMN updated_by SET (pg_attver=25327385968);
ALTER TABLE ONLY system.profile_action ALTER COLUMN object_version SET (pg_attver=25327385968);
ALTER TABLE ONLY system.profile_action ALTER COLUMN profile_code SET (pg_attver=25327385968);
ALTER TABLE ONLY system.profile_action ALTER COLUMN action_code SET (pg_attver=25327385968);
ALTER TABLE ONLY system.profile_action ALTER COLUMN read SET (pg_attver=25327385968);
ALTER TABLE ONLY system.profile_action ALTER COLUMN write SET (pg_attver=25327385968);
ALTER TABLE ONLY system.profile_action ALTER COLUMN execute SET (pg_attver=25327385968);


ALTER TABLE system.profile_action OWNER TO pa_owner_role;

--
-- TOC entry 4603 (class 0 OID 0)
-- Dependencies: 229
-- Name: TABLE profile_action; Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON TABLE system.profile_action IS 'Actions for each profile and authorization setting';


--
-- TOC entry 244 (class 1259 OID 406206)
-- Name: python_scripting; Type: TABLE; Schema: system; Owner: pa_owner_role
--

CREATE TABLE system.python_scripting (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    script_id bigint NOT NULL,
    class_name character varying(48) NOT NULL,
    method_name character varying(48) NOT NULL,
    trigger character(1) NOT NULL,
    description character varying(200) NOT NULL,
    note text,
    script text NOT NULL,
    company_id integer NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    is_system_object boolean DEFAULT false NOT NULL
);
ALTER TABLE ONLY system.python_scripting ALTER COLUMN created_at SET (pg_attver=25327827608);
ALTER TABLE ONLY system.python_scripting ALTER COLUMN created_by SET (pg_attver=25327827608);
ALTER TABLE ONLY system.python_scripting ALTER COLUMN updated_at SET (pg_attver=25327827608);
ALTER TABLE ONLY system.python_scripting ALTER COLUMN updated_by SET (pg_attver=25327827608);
ALTER TABLE ONLY system.python_scripting ALTER COLUMN object_version SET (pg_attver=25327827608);
ALTER TABLE ONLY system.python_scripting ALTER COLUMN script_id SET (pg_attver=25327827608);
ALTER TABLE ONLY system.python_scripting ALTER COLUMN class_name SET (pg_attver=25327827608);
ALTER TABLE ONLY system.python_scripting ALTER COLUMN method_name SET (pg_attver=25327827608);
ALTER TABLE ONLY system.python_scripting ALTER COLUMN trigger SET (pg_attver=25327827608);
ALTER TABLE ONLY system.python_scripting ALTER COLUMN description SET (pg_attver=25327827608);
ALTER TABLE ONLY system.python_scripting ALTER COLUMN note SET (pg_attver=25327827608);
ALTER TABLE ONLY system.python_scripting ALTER COLUMN script SET (pg_attver=25327827608);
ALTER TABLE ONLY system.python_scripting ALTER COLUMN company_id SET (pg_attver=25327827608);
ALTER TABLE ONLY system.python_scripting ALTER COLUMN is_active SET (pg_attver=25327827608);
ALTER TABLE ONLY system.python_scripting ALTER COLUMN is_system_object SET (pg_attver=25327827608);


ALTER TABLE system.python_scripting OWNER TO pa_owner_role;

--
-- TOC entry 4604 (class 0 OID 0)
-- Dependencies: 244
-- Name: TABLE python_scripting; Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON TABLE system.python_scripting IS 'Python scripting';


--
-- TOC entry 243 (class 1259 OID 406205)
-- Name: python_scripting_script_id_seq; Type: SEQUENCE; Schema: system; Owner: pa_owner_role
--

ALTER TABLE system.python_scripting ALTER COLUMN script_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME system.python_scripting_script_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 236 (class 1259 OID 406104)
-- Name: report; Type: TABLE; Schema: system; Owner: pa_owner_role
--

CREATE TABLE system.report (
    created_at timestamp(3) with time zone NOT NULL,
    created_by text NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL,
    updated_by text NOT NULL,
    object_version integer NOT NULL,
    report_id bigint NOT NULL,
    print_method character(1) NOT NULL,
    report_code character varying(48) NOT NULL,
    l10n character(5) NOT NULL,
    report_class character varying(48) NOT NULL,
    description text NOT NULL,
    xml_data xml NOT NULL,
    is_system_object boolean DEFAULT false NOT NULL,
    CONSTRAINT report_print_method_check CHECK ((print_method = ANY (ARRAY['D'::bpchar, 'E'::bpchar])))
);
ALTER TABLE ONLY system.report ALTER COLUMN created_at SET (pg_attver=25327646032);
ALTER TABLE ONLY system.report ALTER COLUMN created_by SET (pg_attver=25327646032);
ALTER TABLE ONLY system.report ALTER COLUMN updated_at SET (pg_attver=25327646032);
ALTER TABLE ONLY system.report ALTER COLUMN updated_by SET (pg_attver=25327646032);
ALTER TABLE ONLY system.report ALTER COLUMN object_version SET (pg_attver=25327646032);
ALTER TABLE ONLY system.report ALTER COLUMN report_id SET (pg_attver=25327646032);
ALTER TABLE ONLY system.report ALTER COLUMN print_method SET (pg_attver=25327646032);
ALTER TABLE ONLY system.report ALTER COLUMN report_code SET (pg_attver=25327646032);
ALTER TABLE ONLY system.report ALTER COLUMN l10n SET (pg_attver=25327646032);
ALTER TABLE ONLY system.report ALTER COLUMN report_class SET (pg_attver=25327646032);
ALTER TABLE ONLY system.report ALTER COLUMN description SET (pg_attver=25327646032);
ALTER TABLE ONLY system.report ALTER COLUMN xml_data SET (pg_attver=25327646032);
ALTER TABLE ONLY system.report ALTER COLUMN is_system_object SET (pg_attver=25327646032);


ALTER TABLE system.report OWNER TO pa_owner_role;

--
-- TOC entry 4605 (class 0 OID 0)
-- Dependencies: 236
-- Name: TABLE report; Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON TABLE system.report IS 'Reports list and definition table';


--
-- TOC entry 235 (class 1259 OID 406103)
-- Name: report_report_id_seq; Type: SEQUENCE; Schema: system; Owner: pa_owner_role
--

ALTER TABLE system.report ALTER COLUMN report_id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME system.report_report_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 223 (class 1259 OID 405858)
-- Name: settings; Type: TABLE; Schema: system; Owner: pa_owner_role
--

CREATE TABLE system.settings (
    setting character varying(48) NOT NULL,
    setting_value text,
    description text
);
ALTER TABLE ONLY system.settings ALTER COLUMN setting SET (pg_attver=25327236992);
ALTER TABLE ONLY system.settings ALTER COLUMN setting_value SET (pg_attver=25327236992);
ALTER TABLE ONLY system.settings ALTER COLUMN description SET (pg_attver=25327236992);


ALTER TABLE system.settings OWNER TO pa_owner_role;

--
-- TOC entry 4606 (class 0 OID 0)
-- Dependencies: 223
-- Name: TABLE settings; Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON TABLE system.settings IS 'pySagra system settings table, whole application system parameters';


--
-- TOC entry 224 (class 1259 OID 405869)
-- Name: version; Type: TABLE; Schema: system; Owner: pa_owner_role
--

CREATE TABLE system.version (
    major integer NOT NULL,
    minor integer NOT NULL,
    patch integer NOT NULL,
    tag character varying(16),
    installed_at timestamp(3) with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    description character varying(60),
    note text,
    CONSTRAINT version_major_check CHECK (((major >= 0) AND (major <= 999))),
    CONSTRAINT version_minor_check CHECK (((minor >= 0) AND (minor <= 999))),
    CONSTRAINT version_patch_check CHECK (((patch >= 0) AND (patch <= 99999)))
);
ALTER TABLE ONLY system.version ALTER COLUMN major SET (pg_attver=25327263992);
ALTER TABLE ONLY system.version ALTER COLUMN minor SET (pg_attver=25327263992);
ALTER TABLE ONLY system.version ALTER COLUMN patch SET (pg_attver=25327263992);
ALTER TABLE ONLY system.version ALTER COLUMN tag SET (pg_attver=25327263992);
ALTER TABLE ONLY system.version ALTER COLUMN installed_at SET (pg_attver=25327263992);
ALTER TABLE ONLY system.version ALTER COLUMN description SET (pg_attver=25327263992);
ALTER TABLE ONLY system.version ALTER COLUMN note SET (pg_attver=25327263992);


ALTER TABLE system.version OWNER TO pa_owner_role;

--
-- TOC entry 4607 (class 0 OID 0)
-- Dependencies: 224
-- Name: TABLE version; Type: COMMENT; Schema: system; Owner: pa_owner_role
--

COMMENT ON TABLE system.version IS 'pySagra version history, the current version is the latest';


--
-- TOC entry 4489 (class 0 OID 406238)
-- Dependencies: 246
-- Data for Name: cash_desk; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.cash_desk (created_at, created_by, updated_at, updated_by, object_version, company_id, cash_desk_id, hostname, cash_desk_description, note, external_code) FROM stdin;
\.


--
-- TOC entry 4493 (class 0 OID 406291)
-- Dependencies: 250
-- Data for Name: department; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.department (created_at, created_by, updated_at, updated_by, object_version, company_id, department_id, description, sorting, is_obsolete, is_menu_container, is_for_takeaway, external_code) FROM stdin;
\.


--
-- TOC entry 4491 (class 0 OID 406264)
-- Dependencies: 248
-- Data for Name: escpos_printer; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.escpos_printer (created_at, created_by, updated_at, updated_by, object_version, company_id, escpos_printer_id, hostname, name, type, host, port, connection_timeout, id_vendor, id_product, usb_timeout, in_endpoint, out_endpoint, note, external_code) FROM stdin;
\.


--
-- TOC entry 4509 (class 0 OID 406597)
-- Dependencies: 266
-- Data for Name: event; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.event (created_at, created_by, updated_at, updated_by, object_version, company_id, event_id, description, start_date, end_date, price_list_id, image, external_code) FROM stdin;
\.


--
-- TOC entry 4513 (class 0 OID 406768)
-- Dependencies: 270
-- Data for Name: inventory; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.inventory (created_at, created_by, updated_at, updated_by, object_version, company_id, inventory_id, event_id, item_id, loaded, unloaded, stock, ordered, available, external_code) FROM stdin;
\.


--
-- TOC entry 4499 (class 0 OID 406405)
-- Dependencies: 256
-- Data for Name: item; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.item (created_at, created_by, updated_at, updated_by, object_version, company_id, item_id, item_type, description, customer_description, department_id, sorting, pos_row, pos_column, normal_background_color, normal_text_color, has_variants, has_inventory_control, has_delivered_control, is_kit_part, is_menu_part, is_salable, is_web_available, web_sorting, is_obsolete, external_code) FROM stdin;
\.


--
-- TOC entry 4503 (class 0 OID 406498)
-- Dependencies: 260
-- Data for Name: item_part; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.item_part (created_at, created_by, updated_at, updated_by, object_version, company_id, item_part_id, item_type, item_id, part_id, quantity, external_code) FROM stdin;
\.


--
-- TOC entry 4501 (class 0 OID 406465)
-- Dependencies: 258
-- Data for Name: item_variant; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.item_variant (created_at, created_by, updated_at, updated_by, object_version, company_id, item_variant_id, item_id, variant_description, sorting, price_delta, external_code) FROM stdin;
\.


--
-- TOC entry 4517 (class 0 OID 406846)
-- Dependencies: 274
-- Data for Name: numbering; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.numbering (created_at, created_by, updated_at, updated_by, object_version, company_id, numbering_id, event_id, event_date, day_part, current_value) FROM stdin;
\.


--
-- TOC entry 4519 (class 0 OID 406883)
-- Dependencies: 276
-- Data for Name: order_header; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.order_header (created_at, created_by, updated_at, updated_by, object_version, company_id, order_header_id, event_id, order_date_time, order_number, order_date, order_time, stat_order_date, stat_order_day_part, cash_desk, delivery, table_num, customer_name, customer_contact, covers, total_amount, discount, cash, change, is_electronic_payment, is_from_web, status, fulfillment_date, external_code) FROM stdin;
\.


--
-- TOC entry 4521 (class 0 OID 406940)
-- Dependencies: 278
-- Data for Name: order_header_department; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.order_header_department (created_at, created_by, updated_at, updated_by, object_version, company_id, order_header_department_id, order_header_id, department_id, note, other_departments, barcode, fulfillment_date, external_code) FROM stdin;
\.


--
-- TOC entry 4523 (class 0 OID 406978)
-- Dependencies: 280
-- Data for Name: order_line; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.order_line (created_at, created_by, updated_at, updated_by, object_version, company_id, order_line_id, order_header_id, item_id, variants, quantity, price, amount, external_code) FROM stdin;
\.


--
-- TOC entry 4525 (class 0 OID 407021)
-- Dependencies: 282
-- Data for Name: order_line_department; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.order_line_department (created_at, created_by, updated_at, updated_by, object_version, company_id, order_line_department_id, order_header_department_id, event_id, event_date, day_part, item_id, variants, quantity, ordered_quantity, delivered_quantity, external_code) FROM stdin;
\.


--
-- TOC entry 4495 (class 0 OID 406326)
-- Dependencies: 252
-- Data for Name: order_print_settings; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.order_print_settings (created_at, created_by, updated_at, updated_by, object_version, company_id, order_print_settings_id, hostname, print_type, department_id, print_copy, print_method, number_of_copies, driver_report, driver_printer, escpos_report, escpos_printer, external_code) FROM stdin;
\.


--
-- TOC entry 4515 (class 0 OID 406815)
-- Dependencies: 272
-- Data for Name: ordered_delivered; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.ordered_delivered (company_id, ordered_delivered_id, event_id, event_date, day_part, item_id, ordered, delivered) FROM stdin;
\.


--
-- TOC entry 4505 (class 0 OID 406536)
-- Dependencies: 262
-- Data for Name: price_list; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.price_list (created_at, created_by, updated_at, updated_by, object_version, company_id, price_list_id, description, external_code) FROM stdin;
\.


--
-- TOC entry 4507 (class 0 OID 406559)
-- Dependencies: 264
-- Data for Name: price_list_item; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.price_list_item (created_at, created_by, updated_at, updated_by, object_version, company_id, price_list_item_id, price_list_id, item_id, price, external_code) FROM stdin;
\.


--
-- TOC entry 4497 (class 0 OID 406368)
-- Dependencies: 254
-- Data for Name: seat_map; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.seat_map (created_at, created_by, updated_at, updated_by, object_version, company_id, seat_map_id, table_code, pos_row, pos_column, text_color, background_color, is_unavailable, is_obsolete, external_code) FROM stdin;
\.


--
-- TOC entry 4511 (class 0 OID 406659)
-- Dependencies: 268
-- Data for Name: settings; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.settings (created_at, created_by, updated_at, updated_by, object_version, company_id, normal_background_color, normal_text_color, dinner_start_time, order_number_based_on, menu_description_on_menu_items, order_entry_ui, warning_background_color, warning_text_color, warning_stock_level, critical_background_color, critical_text_color, critical_stock_level, disabled_background_color, disabled_text_color, default_delivery_type, default_payment_type, order_list_tab_position, order_list_rows, order_list_columns, order_list_spacing, order_list_font_family, order_list_font_size, max_covers, automatic_show_variants, always_show_stock_inventory, mandatory_table_number, mandatory_name_for_takeaway, use_table_list, table_list_rows, table_list_columns, table_list_spacing, table_list_font_family, table_list_font_size, check_inactivity, inactivity_time, print_customer_copy, print_department_copy, print_cover_copy, manage_order_progress, ordered_delivered_automatic_update, ordered_delivered_update_interval, inventory_warning_stock_level, inventory_critical_stock_level, quantity_decimal_places, price_decimal_places, amount_decimal_places, currency_symbol) FROM stdin;
2026-12-07 21:01:47.448+01	system	2026-12-07 21:01:47.448+01	system	0	10	#4169E1	#FFFFFF	18	E	f	0	#FFFF00	#000000	10.00	#ff0000	#FFFFFF	5.00	#D3D3D3	#000000	T	C	N	4	4	8	Arial	12	12	f	f	t	t	t	8	8	8	Arial	12	f	180	t	t	t	f	f	0	12.00	4.00	0	2	2	€
\.


--
-- TOC entry 4510 (class 0 OID 406633)
-- Dependencies: 267
-- Data for Name: web_order_server; Type: TABLE DATA; Schema: company; Owner: pa_owner_role
--

COPY company.web_order_server (created_at, created_by, updated_at, updated_by, object_version, company_id, server_address, port_number, encoding_type, user_name, user_password, file_name) FROM stdin;
\.


--
-- TOC entry 4481 (class 0 OID 406130)
-- Dependencies: 238
-- Data for Name: adaptation; Type: TABLE DATA; Schema: system; Owner: pa_owner_role
--

COPY system.adaptation (created_at, created_by, updated_at, updated_by, object_version, adaptation_id, type, class, description, class_sorting, is_default_for_class, report_id, row_count_limit, is_system_object) FROM stdin;
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	1	I	CurrentConnection	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	2	I	ConnectionsHistory	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	3	I	CompanyIndex	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	4	I	CompanyUser	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	5	I	ProfileIndex	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	6	I	ProfileAction	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	7	I	UserIndex	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	8	I	UserCompany	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	9	I	MenuIndex	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	10	I	ToolbarIndex	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	11	I	ReportIndex	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	12	I	MenuItems	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	13	I	ToolbarItems	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	14	I	ScriptingIndex	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	15	I	CashDesk	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	16	I	EscposPrinter	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	17	I	Department	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	18	I	OrderPrintSettings	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	19	I	SeatMap	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	20	I	ItemComponent	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	21	I	ItemVariant	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	22	I	ItemMenu	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	23	I	ItemPrice	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	24	I	ItemIndex	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	25	I	PriceListIndex	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	26	I	PriceListDetail	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	27	I	EventIndex	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	28	I	OrderArchiveDetail	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	29	I	OrderArchiveDepartment	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	30	I	OrderArchiveIndex	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	31	I	OrderArchiveDepartmentDetails	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	32	I	OrderNumbering	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	33	I	Inventory	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	34	I	itemsInventoryKit	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	35	I	itemsInventoryMenu	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	36	I	OrderedDelivered	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	37	I	OrderProgress	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	38	I	SalesSummary	Default	0	t	\N	\N	f
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	39	I	SalesAnalysis	Default	0	t	\N	\N	f
2026-12-07 21:05:30.237+01	system	2026-12-07 21:05:30.237+01	system	0	40	R	COMPANY	Default	0	t	2	\N	f
2026-12-07 21:05:30.237+01	system	2026-12-07 21:05:30.237+01	system	0	41	R	PROFILE	Default	0	t	4	\N	f
2026-12-07 21:05:30.237+01	system	2026-12-07 21:05:30.237+01	system	0	42	R	USER	Default	0	t	6	\N	f
2026-12-07 21:05:30.237+01	system	2026-12-07 21:05:30.237+01	system	0	43	R	TABLE	Default C-R	0	f	10	\N	f
2026-12-07 21:05:30.237+01	system	2026-12-07 21:05:30.237+01	system	0	44	R	TABLE	Default R-C	0	t	12	\N	f
2026-12-07 21:05:30.237+01	system	2026-12-07 21:05:30.237+01	system	0	45	R	ITEM	Default	1	t	16	\N	f
2026-12-07 21:05:30.237+01	system	2026-12-07 21:05:30.237+01	system	0	46	R	PRICE_LIST	Default	0	t	20	\N	f
2026-12-07 21:05:30.237+01	system	2026-12-07 21:05:30.237+01	system	0	47	R	EVENT	Default	0	t	14	\N	f
2026-12-07 21:05:30.237+01	system	2026-12-07 21:05:30.237+01	system	0	48	R	ORDER_LIST	Default	0	t	40	\N	f
2026-12-07 21:05:30.237+01	system	2026-12-07 21:05:30.237+01	system	0	49	R	ITEM	Dettaglio	2	f	18	\N	f
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	50	S	ConnectionForm	Default	0	t	\N	100	f
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	51	S	ConnectionHistoryForm	Default	0	t	\N	100	f
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	52	S	CompanyForm	Default	0	t	\N	100	f
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	53	S	ProfileForm	Default	0	t	\N	100	f
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	54	S	UsersForm	Default	0	t	\N	100	f
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	55	S	MenusForm	Default	0	t	\N	100	f
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	56	S	ToolbarForm	Default	0	t	\N	100	f
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	57	S	ReportForm	Default	0	t	\N	128	f
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	58	S	ScriptingForm	Default	0	t	\N	100	f
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	59	S	OrderPrintSettingsForm	Default	0	t	\N	100	f
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	60	S	SeatMapForm	Default	0	t	\N	1000	f
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	61	S	ItemForm	Default	0	t	\N	1000	f
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	62	S	PriceListForm	Default	0	t	\N	\N	f
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	63	S	EventForm	Default	0	t	\N	\N	f
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	64	S	OrderForm	Default	0	t	\N	1000	f
\.


--
-- TOC entry 4483 (class 0 OID 406157)
-- Dependencies: 240
-- Data for Name: adaptation_settings; Type: TABLE DATA; Schema: system; Owner: pa_owner_role
--

COPY system.adaptation_settings (created_at, created_by, updated_at, updated_by, object_version, adaptation_settings_id, adaptation_id, column_number, sorting, is_visible, size, element_type, layout_row, field_name, negate_state, operator_sql, widget_value) FROM stdin;
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	1	1	0	0	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	2	1	1	1	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	3	1	2	2	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	4	1	3	3	t	150	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	5	1	4	4	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	6	1	5	5	t	150	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	7	1	6	6	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	8	1	7	7	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	9	1	8	8	t	180	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	10	1	9	9	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	11	2	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	12	2	1	1	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	13	2	2	2	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	14	2	3	3	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	15	2	4	4	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	16	2	5	5	t	160	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	17	2	6	6	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	18	2	7	7	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	19	2	8	8	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	20	2	9	9	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	21	2	10	10	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	22	3	0	0	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	23	3	1	1	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	24	3	2	2	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	25	3	3	3	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	26	3	4	4	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	27	3	5	5	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	28	3	6	6	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	29	3	7	7	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	30	4	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	31	4	1	1	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	32	4	2	2	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	33	4	3	3	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	34	4	4	4	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	35	4	5	5	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	36	4	6	6	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	37	4	7	7	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	38	4	8	8	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	39	5	0	0	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	40	5	1	1	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	41	5	2	2	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	42	5	3	3	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	43	5	4	4	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	44	5	5	5	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	45	5	6	6	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	46	6	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	47	6	1	1	t	460	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	48	6	2	2	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	49	6	3	3	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	50	6	4	4	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	51	6	5	5	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	52	6	6	6	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	53	6	7	7	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	54	6	8	8	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	55	7	0	0	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	56	7	1	1	t	230	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	57	7	2	2	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	58	7	3	3	t	110	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	59	7	4	4	t	110	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	60	7	5	5	t	110	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	61	7	6	6	t	110	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	62	7	7	7	t	110	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	63	7	8	8	t	150	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	64	7	9	9	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	65	7	10	10	t	140	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	66	7	11	11	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	67	7	12	12	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	68	7	13	13	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	69	7	14	14	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	70	8	0	0	t	200	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	71	8	1	1	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	72	8	2	2	t	220	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	73	8	3	3	t	220	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	74	8	4	4	t	220	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	75	8	5	5	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	76	8	6	6	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	77	8	7	7	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	78	8	8	8	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	79	9	0	0	t	140	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	80	9	1	1	t	280	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	81	9	2	2	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	82	9	3	3	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	83	9	4	4	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	84	9	5	5	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	85	9	6	6	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	86	10	0	0	t	140	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	87	10	1	1	t	280	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	88	10	2	2	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	89	10	3	3	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	90	10	4	4	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	91	10	5	5	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	92	10	6	6	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	93	11	0	0	t	60	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	94	11	1	1	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	95	11	2	2	t	280	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	96	11	3	3	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	97	11	4	4	t	180	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	98	11	5	5	t	400	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	99	11	6	6	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	100	11	7	7	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	101	11	8	8	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	102	11	9	9	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	103	11	10	10	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	104	12	0	0	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	105	12	1	1	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	106	12	2	2	t	160	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	107	12	3	3	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	108	12	4	4	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	109	12	5	5	t	360	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	110	12	6	6	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	111	12	7	7	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	112	12	8	8	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	113	12	9	9	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	114	13	0	0	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	115	13	1	1	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	116	13	2	2	t	160	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	117	13	3	3	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	118	13	4	4	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	119	13	5	5	t	360	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	120	13	6	6	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	121	13	7	7	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	122	13	8	8	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	123	13	9	9	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	124	14	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	125	14	1	1	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	126	14	2	2	t	200	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	127	14	3	3	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	128	14	4	4	t	440	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	129	14	5	5	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	130	14	6	6	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	131	14	7	7	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	132	14	8	8	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	133	14	9	9	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	134	14	10	10	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	135	14	11	11	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	136	14	12	12	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	137	15	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	138	15	1	1	t	200	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	139	15	2	2	t	180	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	140	15	3	3	t	360	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	141	15	4	4	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	142	15	5	5	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	143	15	6	6	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	144	15	7	7	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	145	16	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	146	16	1	1	t	150	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	147	16	2	2	t	150	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	148	16	3	3	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	149	16	4	4	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	150	16	5	5	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	151	16	6	6	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	152	16	7	7	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	153	16	8	8	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	154	16	9	9	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	155	16	10	10	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	156	16	11	11	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	157	16	12	12	t	200	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	158	16	13	13	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	159	16	14	14	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	160	16	15	15	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	161	16	16	16	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	162	17	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	163	17	1	1	t	200	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	164	17	2	2	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	165	17	3	3	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	166	17	4	4	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	167	17	5	5	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	168	17	6	6	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	169	17	7	7	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	170	17	8	8	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	171	17	9	9	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	172	18	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	173	18	1	1	t	160	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	174	18	2	2	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	175	18	3	3	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	176	18	4	4	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	177	18	5	5	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	178	18	6	6	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	179	18	7	7	t	260	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	180	18	8	8	t	137	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	181	18	9	9	t	260	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	182	18	10	10	t	149	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	183	18	11	11	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	184	18	12	12	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	185	18	13	13	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	186	18	14	14	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	187	19	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	188	19	1	1	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	189	19	2	2	t	60	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	190	19	3	3	t	60	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	191	19	4	4	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	192	19	5	5	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	193	19	6	6	t	110	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	194	19	7	7	t	110	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	195	19	8	8	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	196	19	9	9	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	197	19	10	10	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	198	19	11	11	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	199	20	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	200	20	1	1	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	201	20	2	2	t	300	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	202	20	3	3	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	203	20	4	4	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	204	20	5	5	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	205	20	6	6	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	206	20	7	7	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	207	21	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	208	21	1	1	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	209	21	2	2	t	300	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	210	21	3	3	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	211	21	4	4	t	140	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	212	21	5	5	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	213	21	6	6	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	214	21	7	7	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	215	21	8	8	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	216	22	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	217	22	1	1	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	218	22	2	2	t	300	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	219	22	3	3	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	220	22	4	4	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	221	22	5	5	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	222	22	6	6	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	223	22	7	7	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	224	23	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	225	23	1	1	t	200	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	226	23	2	2	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	227	23	3	3	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	228	23	4	4	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	229	23	5	5	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	230	23	6	6	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	231	23	7	7	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	232	24	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	233	24	1	1	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	234	24	2	2	t	220	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	235	24	3	3	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	236	24	4	4	t	60	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	237	24	5	5	t	60	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	238	24	6	6	t	60	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	239	24	7	7	t	110	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	240	24	8	8	t	110	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	241	24	9	9	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	242	24	10	10	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	243	24	11	11	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	244	24	12	12	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	245	24	13	13	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	246	24	14	14	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	247	24	15	15	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	248	24	16	16	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	249	24	17	17	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	250	24	18	18	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	251	24	19	19	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	252	24	20	20	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	253	24	21	21	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	254	25	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	255	25	1	1	t	300	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	256	25	2	2	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	257	25	3	3	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	258	25	4	4	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	259	25	5	5	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	260	26	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	261	26	1	1	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	262	26	2	2	t	300	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	263	26	3	3	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	264	26	4	4	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	265	26	5	5	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	266	26	6	6	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	267	26	7	7	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	268	27	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	269	27	1	1	t	360	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	270	27	2	2	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	271	27	3	3	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	272	27	4	4	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	273	27	5	5	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	274	27	6	6	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	275	27	7	7	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	276	27	8	8	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	277	27	9	9	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	278	28	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	279	28	1	1	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	280	28	2	2	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	281	28	3	3	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	282	28	4	4	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	283	28	5	5	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	284	28	6	6	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	285	28	7	7	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	286	28	8	8	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	287	28	9	9	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	288	28	10	10	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	289	29	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	290	29	1	1	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	291	29	2	2	t	200	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	292	29	3	3	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	293	29	4	4	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	294	29	5	5	t	200	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	295	29	6	6	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	296	29	7	7	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	297	29	8	8	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	298	29	9	9	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	299	29	10	10	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	300	30	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	301	30	1	1	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	302	30	2	2	t	200	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	303	30	3	3	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	304	30	4	4	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	305	30	5	5	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	306	30	6	6	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	307	30	7	7	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	308	30	8	8	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	309	30	9	9	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	310	30	10	10	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	311	30	11	11	t	60	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	312	30	12	12	t	60	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	313	30	13	13	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	314	30	14	14	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	315	30	15	15	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	316	30	16	16	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	317	30	17	17	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	318	30	18	18	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	319	30	19	19	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	320	30	20	20	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	321	30	21	21	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	322	30	22	22	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	323	30	23	23	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	324	30	24	24	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	325	30	25	25	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	326	31	0	0	t	160	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	327	31	1	1	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	328	31	2	2	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	329	31	3	3	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	330	31	4	4	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	331	31	5	5	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	332	32	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	333	32	1	1	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	334	32	2	2	t	140	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	335	32	3	3	t	140	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	336	32	4	4	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	337	32	5	5	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	338	32	6	6	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	339	32	7	7	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	340	32	8	8	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	341	33	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	342	33	1	1	t	200	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	343	33	2	2	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	344	33	3	3	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	345	33	4	4	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	346	33	5	5	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	347	33	6	6	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	348	33	7	7	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	349	33	8	8	t	140	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	350	33	9	9	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	351	33	10	10	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	352	33	11	11	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	353	33	12	12	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	354	34	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	355	34	1	1	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	356	34	2	2	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	357	35	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	358	35	1	1	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	359	35	2	2	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	360	36	0	0	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	361	36	1	1	t	130	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	362	36	2	2	t	110	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	363	36	3	3	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	364	36	4	4	t	320	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	365	36	5	5	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	366	36	6	6	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	367	37	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	368	37	1	1	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	369	37	2	2	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	370	37	3	3	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	371	37	4	4	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	372	37	5	5	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	373	37	6	6	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	374	37	7	7	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	375	37	8	8	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	376	37	9	9	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	377	37	10	10	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	378	37	11	11	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	379	37	12	12	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	380	37	13	13	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	381	37	14	14	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	382	37	15	15	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	383	37	16	16	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	384	37	17	17	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	385	37	18	18	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	386	37	19	19	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	387	37	20	20	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	388	37	21	21	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	389	37	22	22	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	390	37	23	23	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	391	37	24	24	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	392	37	25	25	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	393	37	26	26	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	394	37	27	27	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	395	37	28	28	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	396	37	29	29	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	397	37	30	30	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	398	37	31	31	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	399	38	0	0	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	400	38	1	1	t	240	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	401	38	2	2	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	402	38	3	3	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	403	38	4	4	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	404	38	5	5	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	405	38	6	6	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	406	38	7	7	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	407	38	8	8	t	80	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	408	38	9	9	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	409	38	10	10	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	410	38	11	11	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	411	38	12	12	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	412	38	13	13	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	413	38	14	14	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	414	38	15	15	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	415	38	16	16	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	416	38	17	17	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	417	38	18	18	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	418	38	19	19	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	419	38	20	20	t	100	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	420	38	21	21	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	421	38	22	22	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	422	38	23	23	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	423	38	24	24	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	424	38	25	25	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	425	38	26	26	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	426	38	27	27	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	427	38	28	28	f	0	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	428	38	29	29	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	429	39	0	0	t	400	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	430	39	1	1	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	431	39	2	2	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:23.672+01	system	2026-12-07 21:05:23.672+01	system	0	432	39	3	3	t	120	\N	\N	\N	\N	\N	\N
2026-12-07 21:05:30.237+01	system	2026-12-07 21:05:30.237+01	system	0	433	41	\N	\N	\N	\N	P	0	printDetails	\N	\N	False
2026-12-07 21:05:30.237+01	system	2026-12-07 21:05:30.237+01	system	0	434	42	\N	\N	\N	\N	P	0	printCompanyAccess	\N	\N	False
2026-12-07 21:05:30.237+01	system	2026-12-07 21:05:30.237+01	system	0	435	47	\N	\N	\N	\N	P	0	printImage	\N	\N	False
2026-12-07 21:05:30.237+01	system	2026-12-07 21:05:30.237+01	system	0	436	48	\N	\N	\N	\N	P	0	printDetails	\N	\N	False
2026-12-07 21:05:30.237+01	system	2026-12-07 21:05:30.237+01	system	0	437	49	\N	\N	\N	\N	P	0	printVariants	\N	\N	False
2026-12-07 21:05:30.237+01	system	2026-12-07 21:05:30.237+01	system	0	438	49	\N	\N	\N	\N	P	1	printKitParts	\N	\N	False
2026-12-07 21:05:30.237+01	system	2026-12-07 21:05:30.237+01	system	0	439	49	\N	\N	\N	\N	P	2	printMenuParts	\N	\N	False
2026-12-07 21:05:30.237+01	system	2026-12-07 21:05:30.237+01	system	0	440	49	\N	\N	\N	\N	P	3	printPrices	\N	\N	True
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	441	50	\N	\N	\N	\N	S	0	a.access_date	\N	DESC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	442	51	\N	\N	\N	\N	S	0	login_datetime	\N	DESC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	443	51	\N	\N	\N	\N	S	1	logout_datetime	\N	DESC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	444	52	\N	\N	\N	\N	S	0	company_id	\N	ASC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	445	53	\N	\N	\N	\N	S	0	is_system_object	\N	DESC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	446	53	\N	\N	\N	\N	S	1	profile_code	\N	ASC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	447	54	\N	\N	\N	\N	S	0	is_system_object	\N	DESC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	448	54	\N	\N	\N	\N	S	1	user_code	\N	ASC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	449	55	\N	\N	\N	\N	S	0	is_system_object	\N	DESC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	450	55	\N	\N	\N	\N	S	1	code	\N	ASC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	451	56	\N	\N	\N	\N	S	0	is_system_object	\N	DESC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	452	56	\N	\N	\N	\N	S	1	code	\N	ASC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	453	57	\N	\N	\N	\N	S	0	report_id	\N	ASC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	454	58	\N	\N	\N	\N	S	0	script_id	\N	ASC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	455	59	\N	\N	\N	\N	S	0	hostname	\N	ASC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	456	59	\N	\N	\N	\N	S	1	print_type	\N	ASC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	457	59	\N	\N	\N	\N	S	2	department_id	\N	ASC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	458	60	\N	\N	\N	\N	S	0	seat_map_id	\N	ASC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	459	61	\N	\N	\N	\N	S	0	department_id	\N	ASC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	460	61	\N	\N	\N	\N	S	1	description	\N	ASC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	461	62	\N	\N	\N	\N	S	0	price_list_id	\N	ASC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	462	63	\N	\N	\N	\N	S	0	start_date	\N	DESC	None
2026-12-07 21:05:36.996+01	system	2026-12-07 21:05:36.996+01	system	0	463	64	\N	\N	\N	\N	S	0	h.order_header_id	\N	DESC	None
\.


--
-- TOC entry 4485 (class 0 OID 406178)
-- Dependencies: 242
-- Data for Name: adaptation_user_default; Type: TABLE DATA; Schema: system; Owner: pa_owner_role
--

COPY system.adaptation_user_default (created_at, created_by, updated_at, updated_by, object_version, adaptation_user_default_id, type, class, app_user_code, adaptation_id) FROM stdin;
\.


--
-- TOC entry 4476 (class 0 OID 406023)
-- Dependencies: 233
-- Data for Name: app_user; Type: TABLE DATA; Schema: system; Owner: pa_owner_role
--

COPY system.app_user (created_at, created_by, updated_at, updated_by, object_version, user_code, description, user_image, user_password, password_date, new_password_required, is_admin, is_system_object, can_edit_views, can_edit_sortfilters, can_edit_reports, l10n, last_company, last_company_desc, last_login, style_theme, color_scheme, icon_theme, font_family, font_size, tool_button_style, tab_position) FROM stdin;
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	sistema	Amministratore del sistema pySagra	\N	$2a$06$F1IbVdRsTAr.toiQOL7nKe/REAb/SEDA8wANNqQ8hvUhEd7SRCYV6	2026-12-07 21:01:47.411+01	f	t	t	t	t	t	it_IT	\N	\N	\N	\N	\N	flatwoken	\N	\N	\N	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	user	Default user	\N	$2a$06$/Hk2nCv4CiAm70aSjG3Q5.5mIjZfkNqGFJUvbwtf3rB41yJD43xeW	2026-12-07 21:01:47.419+01	f	f	f	f	f	f	en_US	\N	\N	\N	\N	\N	oxygen	\N	\N	\N	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	utente	Utente predefinito	\N	$2a$06$MB3mxpjLl0B3yJd7KxhMuuezdyZ3d9fTIWIzzkR5RhHyGugs3BjWy	2026-12-07 21:01:47.428+01	f	f	f	f	f	f	it_IT	\N	\N	\N	\N	\N	flatwoken	\N	\N	\N	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	pySagraWeb	pySagra web system user	\N	$2a$06$gtXymhs0Zc0qFpif4VGRsuqx6gSL5gjntf9iDJ83aEEs/4NZBQoEG	2026-12-07 21:01:47.436+01	f	f	t	f	f	f	en_US	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:04:53.302+01	system	2	system	pySagra system administrator	\N	$2a$06$T8kPRX08JOMvwskhiP428uAtB0dzdQvkGKG.f2W3/0jjoKOqi6cKa	2026-12-07 21:01:47.401+01	f	t	t	t	t	t	en_US	10	10 pySagra	2026-12-07 21:04:50.357+01	\N	\N	oxygen	\N	\N	\N	\N
\.


--
-- TOC entry 4477 (class 0 OID 406053)
-- Dependencies: 234
-- Data for Name: app_user_company; Type: TABLE DATA; Schema: system; Owner: pa_owner_role
--

COPY system.app_user_company (created_at, created_by, updated_at, updated_by, object_version, app_user_code, company_id, profile_code, menu_code, toolbar_code) FROM stdin;
2026-12-07 21:01:47.448+01	system	2026-12-07 21:01:47.448+01	system	0	system	10	full	m_full_en	t_full_en
2026-12-07 21:01:47.448+01	system	2026-12-07 21:01:47.448+01	system	0	sistema	10	full	m_full_it	t_full_it
2026-12-07 21:01:47.448+01	system	2026-12-07 21:01:47.448+01	system	0	user	10	default	m_default_en	t_default_en
2026-12-07 21:01:47.448+01	system	2026-12-07 21:01:47.448+01	system	0	utente	10	default	m_default_it	t_default_it
2026-12-07 21:01:47.448+01	system	2026-12-07 21:01:47.448+01	system	0	pySagraWeb	10	full	m_full_it	t_full_en
\.


--
-- TOC entry 4475 (class 0 OID 406004)
-- Dependencies: 232
-- Data for Name: company; Type: TABLE DATA; Schema: system; Owner: pa_owner_role
--

COPY system.company (created_at, created_by, updated_at, updated_by, object_version, company_id, description, company_image, is_system_object) FROM stdin;
2026-12-07 21:01:47.448+01	system	2026-12-07 21:01:47.448+01	system	0	10	pySagra	\N	t
\.


--
-- TOC entry 4468 (class 0 OID 405884)
-- Dependencies: 225
-- Data for Name: connection; Type: TABLE DATA; Schema: system; Owner: pa_owner_role
--

COPY system.connection (session_id, access_date, db_user_name, app_user_code, client_name, client_ip, client_port, company_id, profile_code) FROM stdin;
\.


--
-- TOC entry 4470 (class 0 OID 405904)
-- Dependencies: 227
-- Data for Name: connection_history; Type: TABLE DATA; Schema: system; Owner: pa_owner_role
--

COPY system.connection_history (history_id, session_id, login_datetime, logout_datetime, db_user_name, app_user_code, client_name, client_ip, client_port, company_desc, profile_code) FROM stdin;
1	74439	2026-12-07 21:04:50.357+01	2026-12-07 21:06:15.294+01	pa_login_role	system	overflow.local	::1	64513	10 pySagra	full
\.


--
-- TOC entry 4473 (class 0 OID 405968)
-- Dependencies: 230
-- Data for Name: menu_toolbar; Type: TABLE DATA; Schema: system; Owner: pa_owner_role
--

COPY system.menu_toolbar (created_at, created_by, updated_at, updated_by, object_version, type, code, description, is_system_object) FROM stdin;
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	M	m_full_en	Full menu	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	M	m_default_en	Default menu	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	M	m_full_it	Menu completo	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	M	m_default_it	Menu predefinito	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	T	t_full_en	Full	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	T	t_default_en	Default	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	T	t_full_it	Completa	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	T	t_default_it	Predefinita	t
\.


--
-- TOC entry 4474 (class 0 OID 405986)
-- Dependencies: 231
-- Data for Name: menu_toolbar_item; Type: TABLE DATA; Schema: system; Owner: pa_owner_role
--

COPY system.menu_toolbar_item (created_at, created_by, updated_at, updated_by, object_version, parent, child, description, sorting, node_type, action_code) FROM stdin;
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	m_full_en	fs	System	1	M	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	m_full_en	ae	Edit	15	M	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	m_full_en	fh	Help	99	M	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	m_full_it	fs	Sistema	1	M	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	m_full_it	ae	Modifica	15	M	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	m_full_it	fh	Aiuto	99	M	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fscc	\N	1	A	sys_change_company
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fss1	\N	2	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fscp	\N	3	A	sys_change_password
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fss2	\N	4	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fspr	\N	5	A	sys_preferences
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fss3	\N	6	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fscn	\N	9	A	sys_connection
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fscnh	\N	10	A	sys_connection_history
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fss5	\N	11	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fsmc	\N	12	A	sys_company
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fsmp	\N	13	A	sys_profile
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fsmu	\N	14	A	sys_user
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fss6	\N	16	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fsmtm	\N	18	A	sys_menu
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fsmtt	\N	19	A	sys_toolbar
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fsmts	\N	20	A	sys_shortcut
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fss7	\N	21	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fsrp	\N	22	A	sys_report
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fssc	\N	23	A	sys_scripting
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fscu	\N	25	A	sys_customization
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fss8	\N	26	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fs	fsq	\N	27	A	sys_quit
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ae	aenw	\N	1	A	edit_new
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ae	aesa	\N	2	A	edit_save
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ae	aede	\N	3	A	edit_delete
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ae	aerl	\N	4	A	edit_reload
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ae	aes1	\N	5	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ae	aefr	\N	6	A	edit_first
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ae	aepr	\N	7	A	edit_previous
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ae	aene	\N	8	A	edit_next
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ae	aela	\N	9	A	edit_last
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ae	aes2	\N	10	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ae	aefl	\N	11	A	edit_filter
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ae	aecv	\N	12	A	edit_change_view
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ae	aes3	\N	13	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ae	aept	\N	14	A	edit_print
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ae	aeex	\N	15	A	edit_export
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fh	fhi	\N	1	A	help_index
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fh	fhf	\N	2	A	help_faq
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fh	fhs1	\N	3	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fh	fhs	\N	4	A	about_system_info
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fh	fhs2	\N	5	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fh	fha	\N	6	A	about_program
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	fh	fhqt	\N	7	A	about_qt
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	m_default_en	ds	System	1	M	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	m_default_en	ae	Edit	15	M	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	m_default_en	dh	Help	99	M	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	m_default_it	ds	Sistema	1	M	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	m_default_it	ae	Modifica	15	M	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	m_default_it	dh	Aiuto	99	M	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ds	dscc	\N	1	A	sys_change_company
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ds	dss1	\N	2	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ds	dscp	\N	3	A	sys_change_password
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ds	dss2	\N	4	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ds	dspr	\N	5	A	sys_preferences
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ds	dss3	\N	6	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	ds	dsq	\N	7	A	sys_quit
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	dh	dhi	\N	1	A	help_index
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	dh	dhf	\N	2	A	help_faq
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	dh	dhs1	\N	3	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	dh	dhs	\N	4	A	about_system_info
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	dh	dhs2	\N	5	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	dh	dha	\N	6	A	about_program
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	dh	dhqt	\N	7	A	about_qt
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	t_full_en	tae	Edit	2	T	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	t_full_en	tfqa	Quick access	4	T	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	t_full_it	tae	Modifica	2	T	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	t_full_it	tfqa	Accesso rapido	4	T	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	tae	taene	\N	1	A	edit_new
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	tae	taesa	\N	2	A	edit_save
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	tae	taede	\N	3	A	edit_delete
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	tae	taerl	\N	4	A	edit_reload
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	tae	taes1	\N	5	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	tae	taefr	\N	6	A	edit_first
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	tae	taepr	\N	7	A	edit_previous
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	tae	taect	\N	8	W	edit_counter
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	tae	taenx	\N	9	A	edit_next
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	tae	taels	\N	10	A	edit_last
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	tae	taes2	\N	11	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	tae	taefl	\N	12	A	edit_filter
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	tae	taecv	\N	13	A	edit_change_view
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	tae	taes3	\N	14	S	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	tae	taept	\N	15	A	edit_print
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	tae	taeex	\N	16	A	edit_export
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	t_default_en	tae	Edit	2	T	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	t_default_en	tdqa	Quick access	4	T	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	t_default_it	tae	Modifica	2	T	\N
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	t_default_it	tdqa	Accesso rapido	4	T	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	m_full_en	ffi	File	10	M	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	m_full_en	fac	Activity	20	M	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	m_full_en	fst	Statistics	30	M	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	m_full_en	ftl	Tools	40	M	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	m_full_it	ffi	Archivi	10	M	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	m_full_it	fac	Attività	20	M	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	m_full_it	fst	Statistiche	30	M	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	m_full_it	ftl	Strumenti	40	M	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	ffi	fficdk	\N	1	A	app_file_cash_desk
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	ffi	ffiesp	\N	2	A	app_file_escpos_printer
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	ffi	ffidep	\N	3	A	app_file_department
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	ffi	ffiprn	\N	4	A	app_file_order_print_settings
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	ffi	ffisem	\N	5	A	app_file_seat_map
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	ffi	ffiite	\N	6	A	app_file_item
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	ffi	ffiprl	\N	7	A	app_file_price_list
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	ffi	ffieve	\N	8	A	app_file_event
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	ffi	ffiuwo	\N	9	A	app_file_update_wo_server
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	ffi	ffisp1	\N	10	S	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	ffi	ffiord	\N	11	A	app_file_order
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	ffi	ffionm	\N	12	A	app_file_order_number
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	ffi	ffisp2	\N	13	S	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	ffi	ffiset	\N	14	A	app_file_settings
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	fac	facord	\N	1	A	app_activity_order_entry
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	fac	facsp1	\N	2	S	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	fac	facsti	\N	3	A	app_activity_inventory
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	fac	faccun	\N	4	A	app_activity_ordered_delivered
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	fac	facopr	\N	5	A	app_activity_order_progress
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	fac	facsp2	\N	6	S	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	fac	facins	\N	7	A	app_activity_sales_summary
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	fst	fstana	\N	1	A	app_statistics_analysis
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	fst	fstpnt	\N	2	A	app_statistics_print
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	fst	fstsp1	\N	3	S	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	fst	fstexp	\N	4	A	app_statistics_export
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	ftl	ftlebt	\N	1	A	app_tools_event_based
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	ftl	ftldel	\N	2	A	app_tools_delete
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	ftl	ftlcpy	\N	3	A	app_tools_copy
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	m_default_en	dfi	File	10	M	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	m_default_en	dac	Activity	20	M	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	m_default_en	dst	Statistics	30	M	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	m_default_en	dtl	Tools	40	M	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	m_default_it	dfi	Archivi	10	M	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	m_default_it	dac	Attività	20	M	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	m_default_it	dst	Statistiche	30	M	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	m_default_it	dtl	Strumenti	40	M	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dfi	dficdk	\N	1	A	app_file_cash_desk
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dfi	dfiesp	\N	1	A	app_file_escpos_printer
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dfi	dfidep	\N	2	A	app_file_department
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dfi	dfiprn	\N	3	A	app_file_order_print_settings
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dfi	dfisem	\N	4	A	app_file_seat_map
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dfi	dfiite	\N	5	A	app_file_item
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dfi	dfiprl	\N	6	A	app_file_price_list
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dfi	dfieve	\N	7	A	app_file_event
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dfi	dfiuwo	\N	8	A	app_file_update_wo_server
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dfi	dfisp1	\N	9	S	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dfi	dfiord	\N	10	A	app_file_order
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dfi	dfionm	\N	11	A	app_file_order_number
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dfi	dfisp2	\N	12	S	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dfi	dfiset	\N	13	A	app_file_settings
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dac	dacord	\N	1	A	app_activity_order_entry
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dac	dacsp1	\N	2	S	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dac	dacsti	\N	3	A	app_activity_inventory
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dac	daccsa	\N	4	A	app_activity_ordered_delivered
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dac	dacopr	\N	5	A	app_activity_order_progress
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dac	dacsp2	\N	6	S	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dac	dacins	\N	7	A	app_activity_sales_summary
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dst	dstana	\N	1	A	app_statistics_analysis
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dst	dstpnt	\N	2	A	app_statistics_print
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dst	dstsp1	\N	3	S	\N
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dst	dstexp	\N	4	A	app_statistics_export
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dtl	dtlebt	\N	1	A	app_tools_event_based
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dtl	dtldel	\N	2	A	app_tools_delete
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	dtl	dtlcpy	\N	3	A	app_tools_copy
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	tfqa	tfqaord	\N	1	A	app_activity_order_entry
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	tdqa	tdqaord	\N	1	A	app_activity_order_entry
\.


--
-- TOC entry 4471 (class 0 OID 405925)
-- Dependencies: 228
-- Data for Name: profile; Type: TABLE DATA; Schema: system; Owner: pa_owner_role
--

COPY system.profile (created_at, created_by, updated_at, updated_by, object_version, profile_code, description, is_system_object) FROM stdin;
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	Default profile	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	Full privileges profile	t
\.


--
-- TOC entry 4472 (class 0 OID 405942)
-- Dependencies: 229
-- Data for Name: profile_action; Type: TABLE DATA; Schema: system; Owner: pa_owner_role
--

COPY system.profile_action (created_at, created_by, updated_at, updated_by, object_version, profile_code, action_code, read, write, execute) FROM stdin;
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	sys_change_company	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	sys_change_password	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	sys_preferences	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	sys_quit	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	sys_company	t	t	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	sys_connection	t	t	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	sys_connection_history	t	t	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	sys_user	t	t	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	sys_profile	t	t	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	sys_menu	t	t	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	sys_toolbar	t	t	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	sys_report	t	t	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	sys_scripting	t	t	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	sys_customization	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	edit_new	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	edit_save	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	edit_delete	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	edit_reload	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	edit_first	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	edit_previous	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	edit_counter	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	edit_next	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	edit_last	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	edit_filter	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	edit_change_view	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	edit_print	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	edit_export	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	help_index	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	help_faq	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	about_program	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	about_qt	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	full	about_system_info	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	sys_change_company	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	sys_change_password	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	sys_preferences	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	sys_quit	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	edit_new	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	edit_save	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	edit_delete	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	edit_reload	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	edit_first	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	edit_previous	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	edit_counter	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	edit_next	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	edit_last	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	edit_filter	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	edit_change_view	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	edit_print	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	edit_export	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	help_index	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	help_faq	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	about_program	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	about_qt	f	f	t
2026-12-07 21:01:47.35+01	system	2026-12-07 21:01:47.35+01	system	0	default	about_system_info	f	f	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_file_cash_desk	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_file_escpos_printer	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_file_department	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_file_order_print_settings	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_file_seat_map	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_file_item	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_file_price_list	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_file_event	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_file_update_wo_server	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_file_order	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_file_order_number	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_file_settings	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_activity_order_entry	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_activity_inventory	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_activity_order_progress	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_activity_ordered_delivered	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_activity_sales_summary	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_statistics_analysis	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_statistics_print	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_statistics_export	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_tools_event_based	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_tools_delete	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	full	app_tools_copy	t	t	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_file_cash_desk	t	f	f
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_file_escpos_printer	t	f	f
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_file_department	t	f	f
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_file_order_print_settings	t	f	f
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_file_seat_map	t	f	f
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_file_item	t	f	f
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_file_price_list	t	f	f
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_file_event	t	f	f
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_file_update_wo_server	f	f	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_file_order	f	f	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_file_order_number	t	f	f
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_file_settings	t	f	f
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_activity_order_entry	f	f	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_activity_inventory	f	f	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_activity_order_progress	f	f	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_activity_ordered_delivered	f	f	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_activity_sales_summary	f	f	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_statistics_analysis	t	f	f
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_statistics_print	f	f	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_statistics_export	f	f	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_tools_event_based	f	f	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_tools_delete	f	f	t
2026-12-07 21:01:47.439+01	system	2026-12-07 21:01:47.439+01	system	0	default	app_tools_copy	f	f	t
\.


--
-- TOC entry 4487 (class 0 OID 406206)
-- Dependencies: 244
-- Data for Name: python_scripting; Type: TABLE DATA; Schema: system; Owner: pa_owner_role
--

COPY system.python_scripting (created_at, created_by, updated_at, updated_by, object_version, script_id, class_name, method_name, trigger, description, note, script, company_id, is_active, is_system_object) FROM stdin;
\.


--
-- TOC entry 4479 (class 0 OID 406104)
-- Dependencies: 236
-- Data for Name: report; Type: TABLE DATA; Schema: system; Owner: pa_owner_role
--

COPY system.report (created_at, created_by, updated_at, updated_by, object_version, report_id, print_method, report_code, l10n, report_class, description, xml_data, is_system_object) FROM stdin;
2026-12-07 21:05:05.38+01	system	2026-12-07 21:05:05.38+01	system	0	1	D	company	en_US	COMPANY	Company list report	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Company list report</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tc.company_id,\n\tc.description,\n\tc.is_system_object,\t\n\tc.company_image,\n\tuc.app_user_code,\n\tu.description,\n\tuc.profile_code,\n\tp.description,\n\tuc.menu_code,\n\tm.description,\n\tuc.toolbar_code,\n\tt.description\nFROM system.company c\nLEFT JOIN system.app_user_company uc ON uc.company_id = c.company_id\nLEFT JOIN system.app_user u ON u.user_code = uc.app_user_code\nLEFT JOIN system.profile p ON p.profile_code = uc.profile_code \nLEFT JOIN system.menu_toolbar m ON m.code = uc.menu_code AND m.type = 'M'\nLEFT JOIN system.menu_toolbar t ON t.code = uc.toolbar_code AND t.type = 'T';\n        </select>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="code" description="Code" type="int">c.company_id</condition>\n            <condition code="description" description="Description" type="str">c.description</condition>\n            <condition code="system" description="Is System" type="bool">c.is_system_object</condition>\n            <condition code="user" description="User" type="str">uc.app_user_code</condition>\n            <condition code="profile" description="Profile" type="bool">uc.profile_code</condition>\n            <condition code="menu" description="Menu" type="str">uc.menu_code</condition>\n            <condition code="toolbar" description="Toolbar" type="str">uc.toolbar</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n        <fieldName>code</fieldName>\n        <fieldName>description</fieldName>\n        <fieldName>is_system</fieldName>\n        <fieldName>image</fieldName>\n        <fieldName>user</fieldName>v\n        <fieldName>user_description</fieldName>\n\t    <fieldName>profile</fieldName>\n        <fieldName>profile_description</fieldName>\n        <fieldName>menu</fieldName>\n        <fieldName>menu_description</fieldName>\n        <fieldName>toolbar</fieldName>\n        <fieldName>toolbar_description</fieldName>\n    </columns>\n    <parameters>\n        <parameter type="bool" id="printDetails" default="False">Print user-company settings</parameter>\n        <parameter type="bool" id="printImage" default="False">Print company image</parameter>\n    </parameters>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Date:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">COMPANY LIST REPORT</label>\n\t\t</band>\n\t\t<band height="20.0" isVisibleParameter="Not printDetails">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="45.0" y1="0.0" x2="45.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="315.0" y1="0.0" x2="315.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="375.0" y1="0.0" x2="375.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n            <label left="5.0" top="2.0" width="50.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Code</label>\n            <label left="50.0" top="2.0" width="300.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Description</label>\n            <label left="320.0" top="2.0" width="50.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">System</label>\n            <label left="380.0" top="2.0" width="170.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Company image</label>\n\t\t</band>\n        <band height="35.0" isVisibleParameter="printDetails">\n\t\t\t<rectangle left="0.0" top="0.0" width="550.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="45.0" y1="0.0" x2="45.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="315.0" y1="0.0" x2="315.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="375.0" y1="0.0" x2="375.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n         \t<label left="5.0" top="2.0" width="50.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Code</label>\n          \t<label left="50.0" top="2.0" width="300.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Description</label>\n            <label left="320.0" top="2.0" width="50.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">System</label>\n            <label left="380.0" top="2.0" width="170.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Company image</label>\n\t\t\t<rectangle left="10.0" top="15.0" width="550.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="210.0" y1="15.0" x2="210.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="320.0" y1="15.0" x2="320.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="430.0" y1="15.0" x2="430.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="15.0" top="17.0" width="200.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">User</label>\n          \t<label left="215.0" top="17.0" width="110.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Profile</label>\n\t\t\t<label left="325.0" top="17.0" width="110.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Menu</label>\n\t\t\t<label left="435.0" top="17.0" width="115.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Toolbar</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="code" reverse="False">\n            <groupHeader>\n\t\t\t\t<band height="20.0" canGrow="True">\n\t\t\t\t\t<field left="5.0" top="3" width="50.0" height="15.0" textAlign="AlignLeft">code</field>\n\t\t\t\t\t<field left="50.0" top="3" width="300.0" height="15.0" canGrow="True">description</field>\n\t\t\t\t\t<field left="320.0" top="3" width="50.0" height="10.0" fontSize="10" textAlign="AlignCenter">is_system</field>\n\t\t\t\t\t<field isVisibleParameter="printImage" left="420.0" top="3" width="64.0" height="64.0" textAlign="AlignHCenter" canGrow="True" aspectRatio="KeepAspectRatioByExpanding">image</field>\n\t\t\t\t</band>\n            </groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="10.0" isVisibleParameter="printDetails"><!-- add space between companies when printing details -->\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n    </groups>\n    <details>\n        <band height="15.0" canGrow="True" isVisible="True" isVisibleParameter="printDetails">\n\t\t\t<field left="15.0" top="2" width="200.0" height="15.0" fontSize="6" textAlign="AlignLeft">user</field>\n        \t<field left="215.0" top="2" width="110.0" height="15.0" fontSize="6" textAlign="AlignLeft">profile</field>\n\t\t\t<field left="325.0" top="2" width="110.0" height="15.0" fontSize="6" textAlign="AlignLeft">menu</field>\n\t\t\t<field left="435.0" top="2" width="115.0" height="15.0" fontSize="6" textAlign="AlignLeft">toolbar</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="25.0">\n\t\t\t<line x1="0.0" y1="5.0" x2="215.0" y2="5.0" lineWidth="0.5"/>\n\t\t\t<label left="5.0" top="10.0" width="200.0" height="10.0" fontItalic="True" fontSize="6">System = Non-editable system object </label>\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Page:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.405+01	system	2026-12-07 21:05:05.405+01	system	0	2	D	company	it_IT	COMPANY	Stampa elenco aziende	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa Elenco Aziende</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tc.company_id,\n\tc.description,\n\tc.is_system_object,\t\n\tc.company_image,\n\tuc.app_user_code,\n\tu.description,\n\tuc.profile_code,\n\tp.description,\n\tuc.menu_code,\n\tm.description,\n\tuc.toolbar_code,\n\tt.description\nFROM system.company c\nLEFT JOIN system.app_user_company uc ON uc.company_id = c.company_id\nLEFT JOIN system.app_user u ON u.user_code = uc.app_user_code\nLEFT JOIN system.profile p ON p.profile_code = uc.profile_code \nLEFT JOIN system.menu_toolbar m ON m.code = uc.menu_code AND m.type = 'M'\nLEFT JOIN system.menu_toolbar t ON t.code = uc.toolbar_code AND t.type = 'T';\n        </select>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="code" description="Codice" type="int">c.company_id</condition>\n            <condition code="description" description="Descrizione" type="str">c.description</condition>\n            <condition code="system" description="Sistema" type="bool">c.is_system_object</condition>\n            <condition code="user" description="Utente" type="str">uc.app_user_code</condition>\n            <condition code="profile" description="Profilo" type="bool">uc.profile_code</condition>\n            <condition code="menu" description="Menu" type="str">uc.menu_code</condition>\n            <condition code="toolbar" description="Toolbar" type="str">uc.toolbar</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n        <fieldName>code</fieldName>\n        <fieldName>description</fieldName>\n        <fieldName>is_system</fieldName>\n        <fieldName>image</fieldName>\n        <fieldName>user</fieldName>v\n        <fieldName>user_description</fieldName>\n\t    <fieldName>profile</fieldName>\n        <fieldName>profile_description</fieldName>\n        <fieldName>menu</fieldName>\n        <fieldName>menu_description</fieldName>\n        <fieldName>toolbar</fieldName>\n        <fieldName>toolbar_description</fieldName>\n    </columns>\n    <parameters>\n        <parameter type="bool" id="printDetails" default="False">Stampa impostazioni utente-azienda</parameter>\n        <parameter type="bool" id="printImage" default="False">Stampa immagine dell'azienda</parameter>\n    </parameters>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Data:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">STAMPA ELENCO AZIENDE</label>\n\t\t</band>\n\t\t<band height="20.0" isVisibleParameter="Not printDetails">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="45.0" y1="0.0" x2="45.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="315.0" y1="0.0" x2="315.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="375.0" y1="0.0" x2="375.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n            <label left="5.0" top="2.0" width="50.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Codice</label>\n            <label left="50.0" top="2.0" width="300.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Descrizione</label>\n            <label left="320.0" top="2.0" width="50.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">Sistema</label>\n            <label left="380.0" top="2.0" width="170.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Immagine</label>\n\t\t</band>\n        <band height="35.0" isVisibleParameter="printDetails">\n\t\t\t<rectangle left="0.0" top="0.0" width="550.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="45.0" y1="0.0" x2="45.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="315.0" y1="0.0" x2="315.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="375.0" y1="0.0" x2="375.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n         \t<label left="5.0" top="2.0" width="50.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Codice</label>\n          \t<label left="50.0" top="2.0" width="300.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Descrizione</label>\n            <label left="320.0" top="2.0" width="50.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">Sistema</label>\n            <label left="380.0" top="2.0" width="170.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Immagine</label>\n\t\t\t<rectangle left="10.0" top="15.0" width="550.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="210.0" y1="15.0" x2="210.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="320.0" y1="15.0" x2="320.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="430.0" y1="15.0" x2="430.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="15.0" top="17.0" width="200.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Utente</label>\n          \t<label left="215.0" top="17.0" width="110.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Profilo</label>\n\t\t\t<label left="325.0" top="17.0" width="110.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Menu</label>\n\t\t\t<label left="435.0" top="17.0" width="115.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Toolbar</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="code" reverse="False">\n            <groupHeader>\n\t\t\t\t<band height="20.0" canGrow="True">\n\t\t\t\t\t<field left="5.0" top="3" width="50.0" height="15.0" textAlign="AlignLeft">code</field>\n\t\t\t\t\t<field left="50.0" top="3" width="300.0" height="15.0" canGrow="True">description</field>\n\t\t\t\t\t<field left="320.0" top="3" width="50.0" height="10.0" fontSize="10" textAlign="AlignCenter">is_system</field>\n\t\t\t\t\t<field isVisibleParameter="printImage" left="420.0" top="3" width="64.0" height="64.0" textAlign="AlignHCenter" canGrow="True" aspectRatio="KeepAspectRatioByExpanding">image</field>\n\t\t\t\t</band>\n            </groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="10.0" isVisibleParameter="printDetails"><!-- add space between companies when printing details -->\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n    </groups>\n    <details>\n        <band height="15.0" canGrow="True" isVisible="True" isVisibleParameter="printDetails">\n\t\t\t<field left="15.0" top="2" width="200.0" height="15.0" fontSize="6" textAlign="AlignLeft">user</field>\n        \t\t<field left="215.0" top="2" width="110.0" height="15.0" fontSize="6" textAlign="AlignLeft">profile</field>\n\t\t\t<field left="325.0" top="2" width="110.0" height="15.0" fontSize="6" textAlign="AlignLeft">menu</field>\n\t\t\t<field left="435.0" top="2" width="115.0" height="15.0" fontSize="6" textAlign="AlignLeft">toolbar</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="25.0">\n\t\t\t<line x1="0.0" y1="5.0" x2="215.0" y2="5.0" lineWidth="0.5"/>\n\t\t\t<label left="5.0" top="10.0" width="200.0" height="10.0" fontItalic="True" fontSize="6">Sistema = Oggetto di sistema non modificabile</label>\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Pagina:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.411+01	system	2026-12-07 21:05:05.411+01	system	0	3	D	profile	en_US	PROFILE	Profile list report	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Profile list report</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tp.profile_code,\n\tp.description,\n\tp.is_system_object,\n    pa.action_code,\n    pa.read,\n\tpa.write,\n\tpa.execute\nFROM system.profile p\nLEFT JOIN system.profile_action pa ON p.profile_code = pa.profile_code;\n        </select>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n\t\t\t<condition code="code" description="Code" type="str">p.profile_code</condition>\n\t\t\t<condition code="description" description="Description" type="str">p.description</condition>\n\t\t\t<condition code="system" description="System" type="bool">p.is_system_object</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n\t\t<fieldName>code</fieldName>\n\t\t<fieldName>description</fieldName>\n\t\t<fieldName>system</fieldName>\n\t\t<fieldName>action</fieldName>\n\t\t<fieldName>read</fieldName>\n\t\t<fieldName>write</fieldName>\n\t\t<fieldName>execute</fieldName>\n    </columns>\n    <parameters>\n\t\t<parameter type="bool" id="printDetails" default="False">Print profile authorizations</parameter>\n    </parameters>\n    <pageHeader>\n\t\t<band height="50.0">\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Date:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">PROFILE LIST REPORT</label>\n\t\t</band>\n\t\t<band height="20.0" isVisibleParameter="Not printDetails">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="70.0" y1="0.0" x2="70.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="500.0" y1="0.0" x2="500.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n           <label left="5.0" top="2.0" width="38.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Code</label>\n           <label left="75.0" top="2.0" width="430.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Description</label>\n           <label left="505.0" top="2.0" width="55.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">System</label>\n\t\t</band>\n\t\t<band height="40.0" isVisibleParameter="printDetails">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="70.0" y1="0.0" x2="70.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="500.0" y1="0.0" x2="500.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n         \t<label left="5.0" top="2.0" width="38.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Code</label>\n        \t<label left="75.0" top="2.0" width="430.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Description</label>\n         \t<label left="505.0" top="2.0" width="55.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">System</label>\n\t\t\t<rectangle left="145.0" top="15.0" width="335.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="390.0" y1="15.0" x2="390.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="150.0" top="17.0" width="300.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Action</label>\n\t\t\t<label left="390.0" top="17.0" width="30.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">R</label>\n\t\t\t<label left="420.0" top="17.0" width="30.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">W</label>\n           <label left="450.0" top="17.0" width="30.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">X</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n\t\t <group field="code" reverse="False">\n            <groupHeader>\n\t\t\t\t<band height="20.0" canGrow="True">\n\t\t\t\t\t<field left="5.0" top="3" width="70.0" height="15.0" textAlign="AlignLeft">code</field>\n\t\t\t\t\t<field left="75.0" top="3" width="430.0" height="15.0" canGrow="True">description</field>\n\t\t\t\t\t<field left="505.0" top="3" width="55.0" height="10.0" fontSize="10" textAlign="AlignCenter">system</field>\n\t\t\t\t</band>\n            </groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="10.0" isVisibleParameter="printDetails"><!-- add space between companies when printing details -->\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n    </groups>\n    <details>\n        <band height="12.0" canGrow="True" isVisible="True" isVisibleParameter="printDetails">\n\t\t\t<field left="150.0" top="2" width="300.0" height="10.0" fontSize="6" textAlign="AlignLeft">action</field>\n\t\t\t<field left="390.0" top="2" width="30.0" height="10.0" fontSize="6" textAlign="AlignHCenter">read</field>\n\t\t\t<field left="420.0" top="2" width="30.0" height="10.0" fontSize="6" textAlign="AlignHCenter">write</field>\n\t\t\t<field left="450.0" top="2" width="30.0" height="10.0" fontSize="6" textAlign="AlignHCenter">execute</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="15">\n\t\t\t<line x1="0.0" y1="0.0" x2="250.0" y2="0.0" lineWidth="0.5"/>\n\t\t\t<label left="5.0" top="5.0" width="200.0" height="10.0" fontItalic="True" fontSize="6">System = Non-editable system object</label>\n\t\t</band>\n\t\t<band height="15.0" isVisibleParameter="printDetails">\n\t\t\t<label left="5.0" top="5.0" width="350.0" height="10.0" fontItalic="True" fontSize="6">R = Read permission   W = Write permission   X = Execute permission</label>\n\t\t\t\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Page:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.419+01	system	2026-12-07 21:05:05.419+01	system	0	4	D	profile	it_IT	PROFILE	Stampa elenco profili	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Profile list report</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tp.profile_code,\n\tp.description,\n\tp.is_system_object,\n    pa.action_code,\n    pa.read,\n\tpa.write,\n\tpa.execute\nFROM system.profile p\nLEFT JOIN system.profile_action pa ON p.profile_code = pa.profile_code;\n        </select>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n\t\t\t<condition code="code" description="Codice" type="str">p.profile_code</condition>\n\t\t\t<condition code="description" description="Descrizione" type="str">p.description</condition>\n\t\t\t<condition code="system" description="Sistema" type="bool">p.is_system_object</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n\t\t<fieldName>code</fieldName>\n\t\t<fieldName>description</fieldName>\n\t\t<fieldName>system</fieldName>\n\t\t<fieldName>action</fieldName>\n\t\t<fieldName>read</fieldName>\n\t\t<fieldName>write</fieldName>\n\t\t<fieldName>execute</fieldName>\n    </columns>\n    <parameters>\n\t\t<parameter type="bool" id="printDetails" default="False">Stampa dettaglio delle autorizzazioni</parameter>\n    </parameters>\n    <pageHeader>\n\t\t<band height="50.0">\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Data:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">STAMPA ELENCO PROFILI</label>\n\t\t</band>\n\t\t<band height="20.0" isVisibleParameter="Not printDetails">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="70.0" y1="0.0" x2="70.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="500.0" y1="0.0" x2="500.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n           <label left="5.0" top="2.0" width="38.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Codice</label>\n           <label left="75.0" top="2.0" width="430.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Descrizione</label>\n           <label left="505.0" top="2.0" width="55.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">Sistema</label>\n\t\t</band>\n\t\t<band height="40.0" isVisibleParameter="printDetails">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="70.0" y1="0.0" x2="70.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="500.0" y1="0.0" x2="500.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n         \t<label left="5.0" top="2.0" width="38.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Codice</label>\n        \t<label left="75.0" top="2.0" width="430.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Descrizione</label>\n         \t<label left="505.0" top="2.0" width="55.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">Sistema</label>\n\t\t\t<rectangle left="145.0" top="15.0" width="335.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="390.0" y1="15.0" x2="390.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="150.0" top="17.0" width="300.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Azione</label>\n\t\t\t<label left="390.0" top="17.0" width="30.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">L</label>\n\t\t\t<label left="420.0" top="17.0" width="30.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">S</label>\n           <label left="450.0" top="17.0" width="30.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">E</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n\t\t <group field="code" reverse="False">\n            <groupHeader>\n\t\t\t\t<band height="20.0" canGrow="True">\n\t\t\t\t\t<field left="5.0" top="3" width="70.0" height="15.0" textAlign="AlignLeft">code</field>\n\t\t\t\t\t<field left="75.0" top="3" width="430.0" height="15.0" canGrow="True">description</field>\n\t\t\t\t\t<field left="505.0" top="3" width="55.0" height="10.0" fontSize="10" textAlign="AlignCenter">system</field>\n\t\t\t\t</band>\n            </groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="10.0" isVisibleParameter="printDetails"><!-- add space between companies when printing details -->\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n    </groups>\n    <details>\n        <band height="12.0" canGrow="True" isVisible="True" isVisibleParameter="printDetails">\n\t\t\t<field left="150.0" top="2" width="300.0" height="10.0" fontSize="6" textAlign="AlignLeft">action</field>\n\t\t\t<field left="390.0" top="2" width="30.0" height="10.0" fontSize="6" textAlign="AlignHCenter">read</field>\n\t\t\t<field left="420.0" top="2" width="30.0" height="10.0" fontSize="6" textAlign="AlignHCenter">write</field>\n\t\t\t<field left="450.0" top="2" width="30.0" height="10.0" fontSize="6" textAlign="AlignHCenter">execute</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="15">\n\t\t\t<line x1="0.0" y1="0.0" x2="250.0" y2="0.0" lineWidth="0.5"/>\n\t\t\t<label left="5.0" top="5.0" width="200.0" height="10.0" fontItalic="True" fontSize="6">Sistema = Oggetto di sistema non modificabile</label>\n\t\t</band>\n\t\t<band height="15.0" isVisibleParameter="printDetails">\n\t\t\t<label left="5.0" top="5.0" width="350.0" height="10.0" fontItalic="True" fontSize="6">L = Permesso di lettura   S = Permesso di scrittura   E = Permesso di esecuzione</label>\n\t\t\t\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Pagina:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.425+01	system	2026-12-07 21:05:05.425+01	system	0	5	D	user	en_US	USER	User list report	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">User list report</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n    \t<select><!-- Select query without where and order by clause -->\nSELECT\n\tu.user_code \t\tAS code,\n\tu.description\t\tAS description,\n\tu.is_admin \t\t\tAS is_admin,\n\tu.is_system_object\tAS is_system_object,\t\n\tu.can_edit_views \tAS can_edit_views,\n\tu.can_edit_sortfilters\tAS can_edit_sortfilters,\n\tu.can_edit_reports \tAS can_edit_reports,\n\tuc.company_id \t\tAS company,\n    cm.description \t\tAS company_description ,\n    uc.profile_code \tAS profile,\n    uc.menu_code \t\tAS menu,\n    uc.toolbar_code \tAS toolbar\nFROM system.app_user u\nLEFT JOIN system.app_user_company uc ON u.user_code = uc.app_user_code\nLEFT JOIN system.company cm ON uc.company_id = cm.company_id;\n        </select>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="code" description="Code" type="str">list.code</condition>\n\t\t\t<condition code="description" description="Description" type="str">list.description</condition>\n\t\t\t<condition code="is_admin" description="Admin" type="bool">list.is_admin</condition>\n\t\t\t<condition code="is_system" description="System" type="bool">list.is_system_object</condition>\n\t\t\t<condition code="can_edit_views" description="Views" type="bool">list.can_edit_views</condition>\n\t\t\t<condition code="can_edit_sortfilters" description="Filters" type="bool">list.can_edit_sortfilters</condition>\n\t\t\t<condition code="can_edit_reports" description="Reports" type="bool">list.can_edit_reports</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n\t\t<fieldName>code</fieldName>\n\t\t<fieldName>description</fieldName>\n\t\t<fieldName>admin</fieldName>\n\t\t<fieldName>system</fieldName>\n\t\t<fieldName>can_views</fieldName>\n\t\t<fieldName>can_sortfilters</fieldName>\n\t\t<fieldName>can_reports</fieldName>\n\t\t<fieldName>company</fieldName>\n\t\t<fieldName>company_description</fieldName>\n\t\t<fieldName>profile</fieldName>\n\t\t<fieldName>menu</fieldName>\n\t\t<fieldName>toolbar</fieldName>\n    </columns>\n    <parameters>\n\t\t<parameter type="bool" id="printCompanyAccess" default="False">Print available companies</parameter>\n    </parameters>\n    <pageHeader>\n       <band height="50.0">\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Date:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">USER LIST REPORT</label>\n\t\t</band>\n\t\t<band height="20.0" isVisibleParameter="Not printCompanyAccess">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="75.0" y1="0.0" x2="75.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="370.0" y1="0.0" x2="370.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="410.0" y1="0.0" x2="410.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="450.0" y1="0.0" x2="450.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="490.0" y1="0.0" x2="490.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="530.0" y1="0.0" x2="530.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n         \t<label left="5.0" top="2.0" width="80.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Code</label>\n         \t<label left="80.0" top="2.0" width="220.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Description</label>\n\t\t\t<label left="370.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">Admin</label>\n        \t<label left="410.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">System</label>\n        \t<label left="450.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">EV</label>\n\t\t\t<label left="490.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">EF</label>\n\t\t\t<label left="530.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">ER</label>\n\t\t</band>\n\t\t<band height="35.0" isVisibleParameter="printCompanyAccess">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="75.0" y1="0.0" x2="75.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="370.0" y1="0.0" x2="370.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="410.0" y1="0.0" x2="410.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="450.0" y1="0.0" x2="450.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="490.0" y1="0.0" x2="490.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="530.0" y1="0.0" x2="530.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n         \t<label left="5.0" top="2.0" width="70.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Code</label>\n          \t<label left="80.0" top="2.0" width="220.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Description</label>\n\t\t\t<label left="370.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">Admin</label>\n          \t<label left="410.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">System</label>\n         \t<label left="450.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">EV</label>\n\t\t\t<label left="490.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">EF</label>\n\t\t\t<label left="530.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">ER</label>\n\t\t\t<rectangle left="10.0" top="15.0" width="520.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="275.0" y1="15.0" x2="275.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="365.0" y1="15.0" x2="365.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="455.0" y1="15.0" x2="455.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="20.0" top="17.0" width="265.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Company code and description</label>\n            <label left="280.0" top="17.0" width="90.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Profile</label>\n\t\t\t<label left="370.0" top="17.0" width="90.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Menu</label>\n\t\t\t<label left="460.0" top="17.0" width="90.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Toolbar</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n\t\t<group field="code">\n            <groupHeader>\n\t\t\t\t<band height="17.0" canGrow="True" isVisible="True">\n\t\t\t\t\t<field left="5.0" top="2" width="80.0" height="15.0" canGrow="True" textAlign="AlignLeft">code</field>\n\t\t\t\t\t<field left="80.0" top="2" width="220.0" height="15.0" canGrow="True" textAlign="AlignLeft">description</field>\n            \t\t<field left="370.0" top="2" width="40.0" height="15.0" fontSize="10" textAlign="AlignCenter">admin</field>\n\t\t\t\t\t<field left="410.0" top="2" width="40.0" height="15.0" fontSize="10" textAlign="AlignCenter">system</field>\n\t\t\t\t\t<field left="450.0" top="2" width="40.0" height="15.0" fontSize="10" textAlign="AlignCenter">can_views</field>\n\t\t\t\t\t<field left="490.0" top="2" width="40.0" height="15.0" fontSize="10" textAlign="AlignCenter">can_sortfilters</field>\n\t\t\t\t\t<field left="530.0" top="2" width="40.0" height="15.0" fontSize="10" textAlign="AlignCenter">can_reports</field>\n        \t\t\t</band>\n\t\t\t</groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="5.0"> <!-- add space between companies and user when printing details -->\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n\t</groups>\n    <details>\n\t\t<band height="12.0" canGrow="True" isVisibleParameter="printCompanyAccess">\n\t\t\t<field left="20.0" top="2" width="30.0" height="10.0" canGrow="True" fontSize="6" textAlign="AlignLeft">company</field>\n\t\t\t<field left="45.0" top="2" width="235.0" height="10.0" canGrow="True" fontSize="6" textAlign="AlignLeft">company_description</field>\n\t\t\t<field left="280.0" top="2" width="90.0" height="10.0" canGrow="True" fontSize="6" textAlign="AlignLeft">profile</field>\n\t\t\t<field left="370.0" top="2" width="90.0" height="10.0" canGrow="True" fontSize="6" textAlign="AlignLeft">menu</field>\n\t\t\t<field left="460.0" top="2" width="90.0" height="10.0" canGrow="True" fontSize="6" textAlign="AlignLeft">toolbar</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="40.0">\n\t\t\t<line x1="0.0" y1="5.0" x2="310.0" y2="5.0" lineWidth="0.5"/>\n\t\t\t<label left="5.0" top="10.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">Admin = System administrator</label>\n\t\t\t<label left="5.0" top="20.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">System = Non editable system object </label>\n\t\t\t<label left="180.0" top="10.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">EV = Can edit views</label>\n\t\t\t<label left="180.0" top="20.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">EF = Can edit filters</label>\n\t\t\t<label left="180.0" top="30.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">ER = Can edit reports</label>\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Page:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.432+01	system	2026-12-07 21:05:05.432+01	system	0	6	D	user	it_IT	USER	Stampa elenco utenti	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa elenco utenti</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n    \t<select><!-- Select query without where and order by clause -->\nSELECT\n\tu.user_code \t\tAS code,\n\tu.description\t\tAS description,\n\tu.is_admin \t\t\tAS is_admin,\n\tu.is_system_object\tAS is_system_object,\t\n\tu.can_edit_views \tAS can_edit_views,\n\tu.can_edit_sortfilters\tAS can_edit_sortfilters,\n\tu.can_edit_reports \tAS can_edit_reports,\n\tuc.company_id \t\tAS company,\n    cm.description \t\tAS company_description ,\n    uc.profile_code \tAS profile,\n    uc.menu_code \t\tAS menu,\n    uc.toolbar_code \tAS toolbar\nFROM system.app_user u\nLEFT JOIN system.app_user_company uc ON u.user_code = uc.app_user_code\nLEFT JOIN system.company cm ON uc.company_id = cm.company_id;\n        </select>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="code" description="Codice" type="str">list.code</condition>\n\t\t\t<condition code="description" description="Descrizione" type="str">list.description</condition>\n\t\t\t<condition code="is_admin" description="Amministratore" type="bool">list.is_admin</condition>\n\t\t\t<condition code="is_system" description="Sistema" type="bool">list.is_system_object</condition>\n\t\t\t<condition code="can_edit_views" description="Viste" type="bool">list.can_edit_views</condition>\n\t\t\t<condition code="can_edit_sortfilters" description="Filtri" type="bool">list.can_edit_sortfilters</condition>\n\t\t\t<condition code="can_edit_reports" description="Reports" type="bool">list.can_edit_reports</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n\t\t<fieldName>code</fieldName>\n\t\t<fieldName>description</fieldName>\n\t\t<fieldName>admin</fieldName>\n\t\t<fieldName>system</fieldName>\n\t\t<fieldName>can_views</fieldName>\n\t\t<fieldName>can_sortfilters</fieldName>\n\t\t<fieldName>can_reports</fieldName>\n\t\t<fieldName>company</fieldName>\n\t\t<fieldName>company_description</fieldName>\n\t\t<fieldName>profile</fieldName>\n\t\t<fieldName>menu</fieldName>\n\t\t<fieldName>toolbar</fieldName>\n    </columns>\n    <parameters>\n\t\t<parameter type="bool" id="printCompanyAccess" default="False">Stampa aziende disponibili</parameter>\n    </parameters>\n    <pageHeader>\n       <band height="50.0">\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Data:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">STAMPA ELENCO UTENTI</label>\n\t\t</band>\n\t\t<band height="20.0" isVisibleParameter="Not printCompanyAccess">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="75.0" y1="0.0" x2="75.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="370.0" y1="0.0" x2="370.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="410.0" y1="0.0" x2="410.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="450.0" y1="0.0" x2="450.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="490.0" y1="0.0" x2="490.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="530.0" y1="0.0" x2="530.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n         \t<label left="5.0" top="2.0" width="80.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Codice</label>\n         \t<label left="80.0" top="2.0" width="220.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Descrizione</label>\n\t\t\t<label left="370.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">Ammin.</label>\n        \t<label left="410.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">Sistema</label>\n        \t<label left="450.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">MV</label>\n\t\t\t<label left="490.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">MF</label>\n\t\t\t<label left="530.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">MR</label>\n\t\t</band>\n\t\t<band height="35.0" isVisibleParameter="printCompanyAccess">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="75.0" y1="0.0" x2="75.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="370.0" y1="0.0" x2="370.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="410.0" y1="0.0" x2="410.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="450.0" y1="0.0" x2="450.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="490.0" y1="0.0" x2="490.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="530.0" y1="0.0" x2="530.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n         \t<label left="5.0" top="2.0" width="70.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Codice</label>\n          \t<label left="80.0" top="2.0" width="220.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Descrizione</label>\n\t\t\t<label left="370.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">Ammin.</label>\n          \t<label left="410.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">Sistema</label>\n         \t<label left="450.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">MV</label>\n\t\t\t<label left="490.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">MF</label>\n\t\t\t<label left="530.0" top="2.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">MR</label>\n\t\t\t<rectangle left="10.0" top="15.0" width="520.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="275.0" y1="15.0" x2="275.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="365.0" y1="15.0" x2="365.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="455.0" y1="15.0" x2="455.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="20.0" top="17.0" width="265.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Codice e descrizione azienda</label>\n            <label left="280.0" top="17.0" width="90.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Profilo</label>\n\t\t\t<label left="370.0" top="17.0" width="90.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Menu</label>\n\t\t\t<label left="460.0" top="17.0" width="90.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Toolbar</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n\t\t<group field="code">\n            <groupHeader>\n\t\t\t\t<band height="17.0" canGrow="True" isVisible="True">\n\t\t\t\t\t<field left="5.0" top="2" width="80.0" height="15.0" canGrow="True" textAlign="AlignLeft">code</field>\n\t\t\t\t\t<field left="80.0" top="2" width="220.0" height="15.0" canGrow="True" textAlign="AlignLeft">description</field>\n            \t\t<field left="370.0" top="2" width="40.0" height="15.0" fontSize="10" textAlign="AlignCenter">admin</field>\n\t\t\t\t\t<field left="410.0" top="2" width="40.0" height="15.0" fontSize="10" textAlign="AlignCenter">system</field>\n\t\t\t\t\t<field left="450.0" top="2" width="40.0" height="15.0" fontSize="10" textAlign="AlignCenter">can_views</field>\n\t\t\t\t\t<field left="490.0" top="2" width="40.0" height="15.0" fontSize="10" textAlign="AlignCenter">can_sortfilters</field>\n\t\t\t\t\t<field left="530.0" top="2" width="40.0" height="15.0" fontSize="10" textAlign="AlignCenter">can_reports</field>\n        \t\t\t</band>\n\t\t\t</groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="5.0"> <!-- add space between companies and user when printing details -->\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n\t</groups>\n    <details>\n\t\t<band height="12.0" canGrow="True" isVisibleParameter="printCompanyAccess">\n\t\t\t<field left="20.0" top="2" width="30.0" height="10.0" canGrow="True" fontSize="6" textAlign="AlignLeft">company</field>\n\t\t\t<field left="45.0" top="2" width="235.0" height="10.0" canGrow="True" fontSize="6" textAlign="AlignLeft">company_description</field>\n\t\t\t<field left="280.0" top="2" width="90.0" height="10.0" canGrow="True" fontSize="6" textAlign="AlignLeft">profile</field>\n\t\t\t<field left="370.0" top="2" width="90.0" height="10.0" canGrow="True" fontSize="6" textAlign="AlignLeft">menu</field>\n\t\t\t<field left="460.0" top="2" width="90.0" height="10.0" canGrow="True" fontSize="6" textAlign="AlignLeft">toolbar</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="40.0">\n\t\t\t<line x1="0.0" y1="5.0" x2="310.0" y2="5.0" lineWidth="0.5"/>\n\t\t\t<label left="5.0" top="10.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">Ammin.  = Amministratore del sistema</label>\n\t\t\t<label left="5.0" top="20.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">Sistema = Oggetto di sistema non modificabile</label>\n\t\t\t<label left="180.0" top="10.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">MV = Può modificare viste</label>\n\t\t\t<label left="180.0" top="20.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">MF = Può modificare filtri</label>\n\t\t\t<label left="180.0" top="30.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">MR = Può modificare report</label>\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Pagina:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.438+01	system	2026-12-07 21:05:05.438+01	system	0	7	D	order_print_settings	en_US	PRINT_SETTINGS	Order print settings	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Print settings</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT\n    s.hostname\t\t\t\t\t\tAS hostname,\n    CASE s.print_type \n\t\tWHEN 'C' THEN 'Customer' \n\t\tWHEN 'V' THEN 'Cover'\n\t\tWHEN 'D' THEN 'Department'\n\tEND \t\t\t\t\t\t\tAS print_type,\n\tCASE s.print_type \n\t\tWHEN 'C' THEN 1 \n\t\tWHEN 'V' THEN 2\n\t\tWHEN 'D' THEN 3\n\tEND \t\t\t\t\t\t\tAS print_type_sort,\n\td.description\t\t\t\t\tAS department,\n\td.sorting\t\t\t\t\t\tAS department_sort,\n\ts.print_copy\t\t\t\t\tAS print_copy,\n\tCASE s.print_method\n\t\tWHEN 'D' THEN 'Driver'\n\t\tWHEN 'E' THEN 'ESC/POS'\n\tEND \t\t\t\t\t\t\tAS print_method,\n\ts.number_of_copies\t\t\t\tAS num_copies,\n\ts.driver_report\t\t\t\t\tAS driver_report,\n\ts.driver_printer\t\t\t\tAS driver_printer,\n\ts.escpos_report\t\t\t\t\tAS escpos_report,\n\tp.name\t\t\t\t\t\t\tAS escpos_printer\nFROM order_print_settings s\nLEFT JOIN department d ON s.department_id = d.department_id\nLEFT JOIN escpos_printer p ON s.escpos_printer = p.escpos_printer_id\n        </select>\n\t\t<where>s.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="hostname" description="Host name" type="str">s.hostname</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n        <fieldName>hostname</fieldName>\n        <fieldName>print_type</fieldName>\n\t\t<fieldName>print_type_sort</fieldName>\n        <fieldName>department</fieldName>\n\t\t<fieldName>department_sort</fieldName>\n\t\t<fieldName>print_copy</fieldName>\n\t\t<fieldName>print_method</fieldName>\n\t\t<fieldName>num_copies</fieldName>\n\t\t<fieldName>driver_report</fieldName>\n\t\t<fieldName>driver_printer</fieldName>\n\t\t<fieldName>escpos_report</fieldName>\n\t\t<fieldName>escpos_printer</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n         <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Company:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Date:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">ORDER PRINT SETTINGS</label>\n\t\t</band>\n\t\t<band height="20.0">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="70.0" y1="0.0" x2="70.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="150.0" y1="0.0" x2="150.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="165.0" y1="0.0" x2="165.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="215.0" y1="0.0" x2="215.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="230.0" y1="0.0" x2="230.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="430.0" y1="0.0" x2="430.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n           <label left="5.0" top="2.0" width="100.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Print type</label>\n\t\t\t<label left="75.0" top="2.0" width="80.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Department</label>\n\t\t\t<label left="155.0" top="2.0" width="15.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">P</label>\n           <label left="170.0" top="2.0" width="50.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Method</label>\n\t\t\t<label left="220.0" top="2.0" width="15.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">N</label>\n           <label left="235.0" top="2.0" width="200.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Report Driver / ESCPOS</label>\n\t\t\t<label left="435.0" top="2.0" width="125.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Printer Driver / ESCPOS</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <group field="hostname" reverse="False">\n\t\t\t<groupHeader>\n\t\t\t\t<band height="20.0">\n\t\t\t\t\t<rectangle left="0.0" top="0.0" width="230.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<label left="5.0" top="2.0" width="70.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Host name:</label>\n\t\t\t\t\t<field left="75.0" top="2.0" width="180.0" height="15.0" textAlign="AlignLeft">hostname</field>\n\t\t\t\t</band>\n\t\t\t</groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="10.0">\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n        <group field="print_type_sort" reverse="False">\n        </group>\n\t\t<group field="department_sort" reverse="False">\n        </group>\n    </groups>\n    <details>\n        <band height="30.0" canGrow="True" isVisible="True">\n\t\t\t<field left="5.0" top="2" width="70.0" height="12.0" textAlign="AlignLeft" suppressRepeated="True">print_type</field>\n\t\t\t<field left="75.0" top="2" width="80.0" height="12.0" textAlign="AlignLeft">department</field>\n\t\t\t<field left="155.0" top="2" width="15.0" height="12.0" textAlign="AlignLeft">print_copy</field>\n\t\t\t<field left="170.0" top="2" width="50.0" height="12.0" textAlign="AlignLeft">print_method</field>\n\t\t\t<field left="220.0" top="2" width="15.0" height="12.0" textAlign="AlignLeft">num_copies</field>\n\t\t\t<field left="235.0" top="2" width="200.0" height="12.0" textAlign="AlignLeft">driver_report</field>\n\t\t\t<field left="435.0" top="2" width="125.0" height="12.0" textAlign="AlignLeft">driver_printer</field>\n\t\t\t<field left="235.0" top="15" width="200.0" height="12.0" textAlign="AlignLeft">escpos_report</field>\n\t\t\t<field left="435.0" top="15" width="125.0" height="12.0" textAlign="AlignLeft">escpos_printer</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="25.0">\n\t\t\t<line x1="0.0" y1="0.0" x2="150.0" y2="0.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="5.0" top="2.0" width="200.0" height="10.0" fontItalic="True" fontSize="6">P = Print a copy</label>\n\t\t\t<label left="5.0" top="12.0" width="200.0" height="10.0" fontItalic="True" fontSize="6">N = Number of copies</label>\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Page:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.44+01	system	2026-12-07 21:05:05.44+01	system	0	8	D	order_print_settings	it_IT	PRINT_SETTINGS	Impostazioni di stampa degli ordini	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Impostazioni di stampa degli ordini</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT\n    s.hostname\t\t\t\t\t\tAS hostname,\n    CASE s.print_type \n\t\tWHEN 'C' THEN 'Customer' \n\t\tWHEN 'V' THEN 'Cover'\n\t\tWHEN 'D' THEN 'Department'\n\tEND \t\t\t\t\t\t\tAS print_type,\n\tCASE s.print_type \n\t\tWHEN 'C' THEN 1 \n\t\tWHEN 'V' THEN 2\n\t\tWHEN 'D' THEN 3\n\tEND \t\t\t\t\t\t\tAS print_type_sort,\n\td.description\t\t\t\t\tAS department,\n\td.sorting\t\t\t\t\t\tAS department_sort,\n\ts.print_copy\t\t\t\t\tAS print_copy,\n\tCASE s.print_method\n\t\tWHEN 'D' THEN 'Driver'\n\t\tWHEN 'E' THEN 'ESC/POS'\n\tEND \t\t\t\t\t\t\tAS print_method,\n\ts.number_of_copies\t\t\t\tAS num_copies,\n\ts.driver_report\t\t\t\t\tAS driver_report,\n\ts.driver_printer\t\t\t\tAS driver_printer,\n\ts.escpos_report\t\t\t\t\tAS escpos_report,\n\tp.name\t\t\t\t\t\t\tAS escpos_printer\nFROM order_print_settings s\nLEFT JOIN department d ON s.department_id = d.department_id\nLEFT JOIN escpos_printer p ON s.escpos_printer = p.escpos_printer_id\n        </select>\n\t\t<where>s.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="hostname" description="Nome computer" type="str">s.hostname</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n        <fieldName>hostname</fieldName>\n        <fieldName>print_type</fieldName>\n\t\t<fieldName>print_type_sort</fieldName>\n        <fieldName>department</fieldName>\n\t\t<fieldName>department_sort</fieldName>\n\t\t<fieldName>print_copy</fieldName>\n\t\t<fieldName>print_method</fieldName>\n\t\t<fieldName>num_copies</fieldName>\n\t\t<fieldName>driver_report</fieldName>\n\t\t<fieldName>driver_printer</fieldName>\n\t\t<fieldName>escpos_report</fieldName>\n\t\t<fieldName>escpos_printer</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n         <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Azienda:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Data:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">IMPOSTAZIONI DI STAMPA DEGLI ORDINI</label>\n\t\t</band>\n\t\t<band height="20.0">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="70.0" y1="0.0" x2="70.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="150.0" y1="0.0" x2="150.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="165.0" y1="0.0" x2="165.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="215.0" y1="0.0" x2="215.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="230.0" y1="0.0" x2="230.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="430.0" y1="0.0" x2="430.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n           <label left="5.0" top="2.0" width="100.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Tipo stampa</label>\n\t\t\t<label left="75.0" top="2.0" width="80.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Reparto</label>\n\t\t\t<label left="155.0" top="2.0" width="15.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">S</label>\n           <label left="170.0" top="2.0" width="50.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Metodo</label>\n\t\t\t<label left="220.0" top="2.0" width="15.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">N</label>\n           <label left="235.0" top="2.0" width="200.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Report Driver / ESCPOS</label>\n\t\t\t<label left="435.0" top="2.0" width="125.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Stampante Driver / ESCPOS</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <group field="hostname" reverse="False">\n\t\t\t<groupHeader>\n\t\t\t\t<band height="20.0">\n\t\t\t\t\t<rectangle left="0.0" top="0.0" width="230.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<label left="5.0" top="2.0" width="70.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Computer:</label>\n\t\t\t\t\t<field left="75.0" top="2.0" width="180.0" height="15.0" textAlign="AlignLeft">hostname</field>\n\t\t\t\t</band>\n\t\t\t</groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="10.0">\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n        <group field="print_type_sort" reverse="False">\n        </group>\n\t\t<group field="department_sort" reverse="False">\n        </group>\n    </groups>\n    <details>\n        <band height="30.0" canGrow="True" isVisible="True">\n\t\t\t<field left="5.0" top="2" width="70.0" height="12.0" textAlign="AlignLeft" suppressRepeated="True">print_type</field>\n\t\t\t<field left="75.0" top="2" width="80.0" height="12.0" textAlign="AlignLeft">department</field>\n\t\t\t<field left="155.0" top="2" width="15.0" height="12.0" textAlign="AlignLeft">print_copy</field>\n\t\t\t<field left="170.0" top="2" width="50.0" height="12.0" textAlign="AlignLeft">print_method</field>\n\t\t\t<field left="220.0" top="2" width="15.0" height="12.0" textAlign="AlignLeft">num_copies</field>\n\t\t\t<field left="235.0" top="2" width="200.0" height="12.0" textAlign="AlignLeft">driver_report</field>\n\t\t\t<field left="435.0" top="2" width="125.0" height="12.0" textAlign="AlignLeft">driver_printer</field>\n\t\t\t<field left="235.0" top="15" width="200.0" height="12.0" textAlign="AlignLeft">escpos_report</field>\n\t\t\t<field left="435.0" top="15" width="125.0" height="12.0" textAlign="AlignLeft">escpos_printer</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="25.0">\n\t\t\t<line x1="0.0" y1="0.0" x2="150.0" y2="0.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="5.0" top="2.0" width="200.0" height="10.0" fontItalic="True" fontSize="6">S = Stampa la copia</label>\n\t\t\t<label left="5.0" top="12.0" width="200.0" height="10.0" fontItalic="True" fontSize="6">N = Numero di copie</label>\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Pagina:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.443+01	system	2026-12-07 21:05:05.443+01	system	0	9	D	table_cr	en_US	TABLE	Table list report C-R	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Table list report C-R</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT\n\tpos_column,\n\tmax(CASE WHEN pos_row = 1 THEN table_code ELSE Null END) AS r1,\n\tmax(CASE WHEN pos_row = 2 THEN table_code ELSE Null END) AS r2,\n\tmax(CASE WHEN pos_row = 3 THEN table_code ELSE Null END) AS r3,\n\tmax(CASE WHEN pos_row = 4 THEN table_code ELSE Null END) AS r4,\n\tmax(CASE WHEN pos_row = 5 THEN table_code ELSE Null END) AS r5,\n\tmax(CASE WHEN pos_row = 6 THEN table_code ELSE Null END) AS r6,\n\tmax(CASE WHEN pos_row = 7 THEN table_code ELSE Null END) AS r7,\n\tmax(CASE WHEN pos_row = 8 THEN table_code ELSE Null END) AS r8,\n\tmax(CASE WHEN pos_row = 9 THEN table_code ELSE Null END) AS r9,\n\tmax(CASE WHEN pos_row = 10 THEN table_code ELSE Null END) AS r10,\n\tmax(CASE WHEN pos_row = 11 THEN table_code ELSE Null END) AS r11,\n\tmax(CASE WHEN pos_row = 12 THEN table_code ELSE Null END) AS r12\nFROM seat_map\n        </select>\n\t\t<where>company_id = system.pa_current_company()</where>\n\t\t<groupBy>pos_column</groupBy>\n\t\t<orderBy>pos_column</orderBy>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="pos_column" description="Column" type="int">pos_column</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n        <fieldName>column</fieldName>\n        <fieldName>r1</fieldName>\n        <fieldName>r2</fieldName>\n        <fieldName>r3</fieldName>\n\t\t<fieldName>r4</fieldName>\n\t\t<fieldName>r5</fieldName>\n\t\t<fieldName>r6</fieldName>\n\t\t<fieldName>r7</fieldName>\n\t\t<fieldName>r8</fieldName>\n\t\t<fieldName>r9</fieldName>\n\t\t<fieldName>r10</fieldName>\n\t\t<fieldName>r11</fieldName>\n\t\t<fieldName>r12</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n         <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Company:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Date:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">TABLE LIST REPORT C x R</label>\n\t\t</band>\n\t\t<band height="20.0">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="43.0" y1="0.0" x2="43.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="86.0" y1="0.0" x2="86.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="129.0" y1="0.0" x2="129.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="172.0" y1="0.0" x2="172.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="215.0" y1="0.0" x2="215.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="258.0" y1="0.0" x2="258.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="301.0" y1="0.0" x2="301.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="344.0" y1="0.0" x2="344.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="387.0" y1="0.0" x2="387.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="430.0" y1="0.0" x2="430.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="473.0" y1="0.0" x2="473.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="516.0" y1="0.0" x2="516.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n        \t<label left="5.0" top="2.0" width="47.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Column</label>\n         \t<label left="52.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Row 1</label>\n         \t<label left="95.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Row 2</label>\n\t\t\t<label left="138.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Row 3</label>\n\t\t\t<label left="181.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Row 4</label>\n\t\t\t<label left="224.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Row 5</label>\n\t\t\t<label left="267.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Row 6</label>\n\t\t\t<label left="310.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Row 7</label>\n\t\t\t<label left="353.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Row 8</label>\n\t\t\t<label left="396.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Row 9</label>\n\t\t\t<label left="439.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Row 10</label>\n\t\t\t<label left="482.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Row 11</label>\n\t\t\t<label left="525.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Row 12</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n    </groups>\n    <details>\n        <band height="17.0" canGrow="True" isVisible="True">\n\t\t\t<field left="5.0" top="3" width="47.0" height="12.0" fontWeight="Bold" textAlign="AlignLeft">column</field>\n\t\t\t<field left="52.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r1</field>\n\t\t\t<field left="95.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r2</field>\n\t\t\t<field left="138.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r3</field>\n\t\t\t<field left="181.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r4</field>\n\t\t\t<field left="224.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r5</field>\n\t\t\t<field left="267.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r6</field>\n\t\t\t<field left="310.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r7</field>\n\t\t\t<field left="353.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r8</field>\n\t\t\t<field left="396.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r9</field>\n\t\t\t<field left="439.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r10</field>\n\t\t\t<field left="482.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r11</field>\n\t\t\t<field left="525.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r12</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="40.0">\n\t\t\t<line x1="0.0" y1="15.0" x2="250.0" y2="15.0" lineWidth="0.5"/>\n\t\t\t<label left="5.0" top="20.0" width="200.0" height="10.0" fontItalic="True" fontSize="6">Note: Only the first 12 rows are shown</label>\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Page:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.445+01	system	2026-12-07 21:05:05.445+01	system	0	10	D	table_cr	it_IT	TABLE	Stampa elenco tavoli C-R	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa elenco tavoli C-R</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT\n\tpos_column,\n\tmax(CASE WHEN pos_row = 1 THEN table_code ELSE Null END) AS r1,\n\tmax(CASE WHEN pos_row = 2 THEN table_code ELSE Null END) AS r2,\n\tmax(CASE WHEN pos_row = 3 THEN table_code ELSE Null END) AS r3,\n\tmax(CASE WHEN pos_row = 4 THEN table_code ELSE Null END) AS r4,\n\tmax(CASE WHEN pos_row = 5 THEN table_code ELSE Null END) AS r5,\n\tmax(CASE WHEN pos_row = 6 THEN table_code ELSE Null END) AS r6,\n\tmax(CASE WHEN pos_row = 7 THEN table_code ELSE Null END) AS r7,\n\tmax(CASE WHEN pos_row = 8 THEN table_code ELSE Null END) AS r8,\n\tmax(CASE WHEN pos_row = 9 THEN table_code ELSE Null END) AS r9,\n\tmax(CASE WHEN pos_row = 10 THEN table_code ELSE Null END) AS r10,\n\tmax(CASE WHEN pos_row = 11 THEN table_code ELSE Null END) AS r11,\n\tmax(CASE WHEN pos_row = 12 THEN table_code ELSE Null END) AS r12\nFROM seat_map\n        </select>\n\t\t<where>company_id = system.pa_current_company()</where>\n\t\t<groupBy>pos_column</groupBy>\n\t\t<orderBy>pos_column</orderBy>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="pos_column" description="Colonna" type="int">pos_column</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n        <fieldName>column</fieldName>\n        <fieldName>r1</fieldName>\n        <fieldName>r2</fieldName>\n        <fieldName>r3</fieldName>\n\t\t<fieldName>r4</fieldName>\n\t\t<fieldName>r5</fieldName>\n\t\t<fieldName>r6</fieldName>\n\t\t<fieldName>r7</fieldName>\n\t\t<fieldName>r8</fieldName>\n\t\t<fieldName>r9</fieldName>\n\t\t<fieldName>r10</fieldName>\n\t\t<fieldName>r11</fieldName>\n\t\t<fieldName>r12</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n         <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Azienda:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Data:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">STAMPA ELENCO TAVOLI C x R</label>\n\t\t</band>\n\t\t<band height="20.0">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="43.0" y1="0.0" x2="43.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="86.0" y1="0.0" x2="86.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="129.0" y1="0.0" x2="129.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="172.0" y1="0.0" x2="172.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="215.0" y1="0.0" x2="215.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="258.0" y1="0.0" x2="258.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="301.0" y1="0.0" x2="301.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="344.0" y1="0.0" x2="344.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="387.0" y1="0.0" x2="387.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="430.0" y1="0.0" x2="430.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="473.0" y1="0.0" x2="473.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="516.0" y1="0.0" x2="516.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n        \t<label left="5.0" top="2.0" width="47.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Colonna</label>\n         \t<label left="52.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Riga 1</label>\n         \t<label left="95.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Riga 2</label>\n\t\t\t<label left="138.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Riga 3</label>\n\t\t\t<label left="181.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Riga 4</label>\n\t\t\t<label left="224.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Riga 5</label>\n\t\t\t<label left="267.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Riga 6</label>\n\t\t\t<label left="310.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Riga 7</label>\n\t\t\t<label left="353.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Riga 8</label>\n\t\t\t<label left="396.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Riga 9</label>\n\t\t\t<label left="439.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Riga 10</label>\n\t\t\t<label left="482.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Riga 11</label>\n\t\t\t<label left="525.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Riga 12</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n    </groups>\n    <details>\n        <band height="17.0" canGrow="True" isVisible="True">\n\t\t\t<field left="5.0" top="3" width="47.0" height="12.0" fontWeight="Bold" textAlign="AlignLeft">column</field>\n\t\t\t<field left="52.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r1</field>\n\t\t\t<field left="95.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r2</field>\n\t\t\t<field left="138.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r3</field>\n\t\t\t<field left="181.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r4</field>\n\t\t\t<field left="224.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r5</field>\n\t\t\t<field left="267.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r6</field>\n\t\t\t<field left="310.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r7</field>\n\t\t\t<field left="353.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r8</field>\n\t\t\t<field left="396.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r9</field>\n\t\t\t<field left="439.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r10</field>\n\t\t\t<field left="482.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r11</field>\n\t\t\t<field left="525.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">r12</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="40.0">\n\t\t\t<line x1="0.0" y1="15.0" x2="250.0" y2="15.0" lineWidth="0.5"/>\n\t\t\t<label left="5.0" top="20.0" width="200.0" height="10.0" fontItalic="True" fontSize="6">Nota: Sono stampate solo le prime 12 righe</label>\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Pagina:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.452+01	system	2026-12-07 21:05:05.452+01	system	0	11	D	table_rc	en_US	TABLE	Table list report R-C	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Table list report R-C</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT\n\tpos_row,\n\tmax(CASE WHEN pos_column = 1 THEN table_code ELSE Null END) AS c1,\n\tmax(CASE WHEN pos_column = 2 THEN table_code ELSE Null END) AS c2,\n\tmax(CASE WHEN pos_column = 3 THEN table_code ELSE Null END) AS c3,\n\tmax(CASE WHEN pos_column = 4 THEN table_code ELSE Null END) AS c4,\n\tmax(CASE WHEN pos_column = 5 THEN table_code ELSE Null END) AS c5,\n\tmax(CASE WHEN pos_column = 6 THEN table_code ELSE Null END) AS c6,\n\tmax(CASE WHEN pos_column = 7 THEN table_code ELSE Null END) AS c7,\n\tmax(CASE WHEN pos_column = 8 THEN table_code ELSE Null END) AS c8,\n\tmax(CASE WHEN pos_column = 9 THEN table_code ELSE Null END) AS c9,\n\tmax(CASE WHEN pos_column = 10 THEN table_code ELSE Null END) AS c10,\n\tmax(CASE WHEN pos_column = 11 THEN table_code ELSE Null END) AS c11,\n\tmax(CASE WHEN pos_column = 12 THEN table_code ELSE Null END) AS c12\nFROM seat_map\n        </select>\n\t\t<where>company_id = system.pa_current_company()</where>\n\t\t<groupBy>pos_row</groupBy>\n\t\t<orderBy>pos_row</orderBy>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="pos_row" description="Row" type="int">pos_row</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n        <fieldName>row</fieldName>\n        <fieldName>c1</fieldName>\n        <fieldName>c2</fieldName>\n        <fieldName>c3</fieldName>\n\t\t<fieldName>c4</fieldName>\n\t\t<fieldName>c5</fieldName>\n\t\t<fieldName>c6</fieldName>\n\t\t<fieldName>c7</fieldName>\n\t\t<fieldName>c8</fieldName>\n\t\t<fieldName>c9</fieldName>\n\t\t<fieldName>c10</fieldName>\n\t\t<fieldName>c11</fieldName>\n\t\t<fieldName>c12</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n         <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Company:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Date:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">TABLE LIST REPORT R x C</label>\n\t\t</band>\n\t\t<band height="20.0">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="39.0" y1="0.0" x2="39.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="82.0" y1="0.0" x2="82.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="125.0" y1="0.0" x2="125.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="168.0" y1="0.0" x2="168.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="211.0" y1="0.0" x2="211.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="254.0" y1="0.0" x2="254.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="297.0" y1="0.0" x2="297.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="340.0" y1="0.0" x2="340.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="383.0" y1="0.0" x2="383.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="426.0" y1="0.0" x2="426.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="469.0" y1="0.0" x2="469.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="512.0" y1="0.0" x2="512.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n           <label left="5.0" top="2.0" width="40.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Row</label>\n           <label left="44.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 1</label>\n           <label left="87.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 2</label>\n\t\t\t<label left="130.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 3</label>\n\t\t\t<label left="173.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 4</label>\n\t\t\t<label left="216.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 5</label>\n\t\t\t<label left="259.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 6</label>\n\t\t\t<label left="302.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 7</label>\n\t\t\t<label left="345.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 8</label>\n\t\t\t<label left="388.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 9</label>\n\t\t\t<label left="431.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 10</label>\n\t\t\t<label left="474.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 11</label>\n\t\t\t<label left="517.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 12</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n    </groups>\n    <details>\n        <band height="17.0" canGrow="True" isVisible="True">\n\t\t\t<field left="5.0" top="3" width="43.0" height="12.0" fontWeight="Bold" textAlign="AlignLeft">row</field>\n\t\t\t<field left="44.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c1</field>\n\t\t\t<field left="87.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c2</field>\n\t\t\t<field left="130.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c3</field>\n\t\t\t<field left="173.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c4</field>\n\t\t\t<field left="216.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c5</field>\n\t\t\t<field left="259.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c6</field>\n\t\t\t<field left="302.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c7</field>\n\t\t\t<field left="345.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c8</field>\n\t\t\t<field left="388.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c9</field>\n\t\t\t<field left="431.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c10</field>\n\t\t\t<field left="474.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c11</field>\n\t\t\t<field left="517.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c12</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="40.0">\n\t\t\t<line x1="0.0" y1="15.0" x2="250.0" y2="15.0" lineWidth="0.5"/>\n\t\t\t<label left="5.0" top="20.0" width="200.0" height="10.0" fontItalic="True" fontSize="6">Note: Only the first 12 columns are shown</label>\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Page:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.456+01	system	2026-12-07 21:05:05.456+01	system	0	12	D	table_rc	it_IT	TABLE	Stampa elenco tavoli R-C	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa elenco tavoli R-C</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT\n\tpos_row,\n\tmax(CASE WHEN pos_column = 1 THEN table_code ELSE Null END) AS c1,\n\tmax(CASE WHEN pos_column = 2 THEN table_code ELSE Null END) AS c2,\n\tmax(CASE WHEN pos_column = 3 THEN table_code ELSE Null END) AS c3,\n\tmax(CASE WHEN pos_column = 4 THEN table_code ELSE Null END) AS c4,\n\tmax(CASE WHEN pos_column = 5 THEN table_code ELSE Null END) AS c5,\n\tmax(CASE WHEN pos_column = 6 THEN table_code ELSE Null END) AS c6,\n\tmax(CASE WHEN pos_column = 7 THEN table_code ELSE Null END) AS c7,\n\tmax(CASE WHEN pos_column = 8 THEN table_code ELSE Null END) AS c8,\n\tmax(CASE WHEN pos_column = 9 THEN table_code ELSE Null END) AS c9,\n\tmax(CASE WHEN pos_column = 10 THEN table_code ELSE Null END) AS c10,\n\tmax(CASE WHEN pos_column = 11 THEN table_code ELSE Null END) AS c11,\n\tmax(CASE WHEN pos_column = 12 THEN table_code ELSE Null END) AS c12\nFROM seat_map\n        </select>\n\t\t<where>company_id = system.pa_current_company()</where>\n\t\t<groupBy>pos_row</groupBy>\n\t\t<orderBy>pos_row</orderBy>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="pos_row" description="Riga" type="int">pos_row</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n        <fieldName>row</fieldName>\n        <fieldName>c1</fieldName>\n        <fieldName>c2</fieldName>\n        <fieldName>c3</fieldName>\n\t\t<fieldName>c4</fieldName>\n\t\t<fieldName>c5</fieldName>\n\t\t<fieldName>c6</fieldName>\n\t\t<fieldName>c7</fieldName>\n\t\t<fieldName>c8</fieldName>\n\t\t<fieldName>c9</fieldName>\n\t\t<fieldName>c10</fieldName>\n\t\t<fieldName>c11</fieldName>\n\t\t<fieldName>c12</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n         <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Azienda:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Data:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">STAMPA ELENCO TAVOLI R x C</label>\n\t\t</band>\n\t\t<band height="20.0">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="39.0" y1="0.0" x2="39.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="82.0" y1="0.0" x2="82.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="125.0" y1="0.0" x2="125.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="168.0" y1="0.0" x2="168.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="211.0" y1="0.0" x2="211.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="254.0" y1="0.0" x2="254.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="297.0" y1="0.0" x2="297.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="340.0" y1="0.0" x2="340.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="383.0" y1="0.0" x2="383.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="426.0" y1="0.0" x2="426.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="469.0" y1="0.0" x2="469.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="512.0" y1="0.0" x2="512.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n           <label left="5.0" top="2.0" width="40.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Riga</label>\n           <label left="44.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 1</label>\n           <label left="87.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 2</label>\n\t\t\t<label left="130.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 3</label>\n\t\t\t<label left="173.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 4</label>\n\t\t\t<label left="216.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 5</label>\n\t\t\t<label left="259.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 6</label>\n\t\t\t<label left="302.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 7</label>\n\t\t\t<label left="345.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 8</label>\n\t\t\t<label left="388.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 9</label>\n\t\t\t<label left="431.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 10</label>\n\t\t\t<label left="474.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 11</label>\n\t\t\t<label left="517.0" top="2.0" width="43.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Col. 12</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n    </groups>\n    <details>\n        <band height="17.0" canGrow="True" isVisible="True">\n\t\t\t<field left="5.0" top="3" width="43.0" height="12.0" fontWeight="Bold" textAlign="AlignLeft">row</field>\n\t\t\t<field left="44.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c1</field>\n\t\t\t<field left="87.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c2</field>\n\t\t\t<field left="130.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c3</field>\n\t\t\t<field left="173.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c4</field>\n\t\t\t<field left="216.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c5</field>\n\t\t\t<field left="259.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c6</field>\n\t\t\t<field left="302.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c7</field>\n\t\t\t<field left="345.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c8</field>\n\t\t\t<field left="388.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c9</field>\n\t\t\t<field left="431.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c10</field>\n\t\t\t<field left="474.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c11</field>\n\t\t\t<field left="517.0" top="2" width="43.0" height="12.0" textAlign="AlignLeft">c12</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="40.0">\n\t\t\t<line x1="0.0" y1="15.0" x2="250.0" y2="15.0" lineWidth="0.5"/>\n\t\t\t<label left="5.0" top="20.0" width="200.0" height="10.0" fontItalic="True" fontSize="6">Nota: Vengono riportate solo le prime 12 colonne</label>\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Pagina:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.459+01	system	2026-12-07 21:05:05.459+01	system	0	13	D	event	en_US	EVENT	Event list report	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Event list report</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\te.description,\n    e.start_date,\n    e.end_date,\n\te.image,\n    pl.description\nFROM event e\nLEFT JOIN price_list pl ON e.price_list_id = pl.price_list_id;\n        </select>\n\t\t<where>e.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="description" description="Description" type="str">e.description</condition>\n\t\t\t<condition code="start_date" description="Start date" type="date">e.start_date</condition>\n\t\t\t<condition code="end_date" description="End date" type="date">e.end_date</condition>\n\t\t\t<condition code="price_list" description="Price list" type="str">pl.description</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n        <fieldName>description</fieldName>\n        <fieldName>start_date</fieldName>\n        <fieldName>end_date</fieldName>\n\t\t<fieldName>image</fieldName>\n\t\t<fieldName>price_list</fieldName>\n    </columns>\n\t<sorting>\n\t\t<sort field="start_date" reverse="True"/>\n\t</sorting>\n    <parameters>\n\t\t<parameter type="bool" id="printImage" default="False">Print event image</parameter>\n    </parameters>\n    <pageHeader>\n\t\t<band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Company:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Date:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">EVENT LIST REPORT</label>\n\t\t</band>\n\t\t<band height="20.0">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="245.0" y1="0.0" x2="245.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="345.0" y1="0.0" x2="345.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="445.0" y1="0.0" x2="445.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="5.0" top="2.0" width="245.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Description</label>\n\t\t\t<label left="250.0" top="2.0" width="100.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Start date</label>\n\t\t\t<label left="350.0" top="2.0" width="100.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">End date</label>\n\t\t\t<label left="450.0" top="2.0" width="100.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Price list</label>\n\t\t</band>\n    </pageHeader>\n    <details>\n        <band height="20.0" canGrow="True" isVisible="True">\n\t\t\t<field left="5.0" top="0" width="245.0" height="20.0" textAlign="AlignLeft">description</field>\n\t\t\t<field left="250.0" top="0" width="100.0" height="20.0" textAlign="AlignLeft">start_date</field>\n\t\t\t<field left="350.0" top="0" width="100.0" height="20.0" textAlign="AlignLeft">end_date</field>\n\t\t\t<field left="450.0" top="0" width="100.0" height="20.0" textAlign="AlignLeft" canGrow="True">price_list</field>\n\t\t\t<field left="100.0" top="20" width="64.0" height="64.0" textAlign="AlignHCenter" canGrow="True" isVisibleParameter="printImage">image</field>\n        </band>\n    </details>\n    <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Page:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.462+01	system	2026-12-07 21:05:05.462+01	system	0	14	D	event	it_IT	EVENT	Stampa elenco eventi	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa elenco eventi</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\te.description,\n    e.start_date,\n    e.end_date,\n\te.image,\n    pl.description\nFROM event e\nLEFT JOIN price_list pl ON e.price_list_id = pl.price_list_id;\n        </select>\n\t\t<where>e.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="description" description="Descrizione" type="str">e.description</condition>\n\t\t\t<condition code="start_date" description="Data inizio" type="date">e.start_date</condition>\n\t\t\t<condition code="end_date" description="Data fine" type="date">e.end_date</condition>\n\t\t\t<condition code="price_list" description="Listino" type="str">pl.description</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n        <fieldName>description</fieldName>\n        <fieldName>start_date</fieldName>\n        <fieldName>end_date</fieldName>\n\t\t<fieldName>image</fieldName>\n\t\t<fieldName>price_list</fieldName>\n    </columns>\n\t<sorting>\n\t\t<sort field="start_date" reverse="True"/>\n\t</sorting>\n    <parameters>\n\t\t<parameter type="bool" id="printImage" default="False">Stampa immagine dell'evento</parameter>\n    </parameters>\n    <pageHeader>\n\t\t<band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Azienda:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Data:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">STAMPA ELENCO EVENTI</label>\n\t\t</band>\n\t\t<band height="20.0">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="245.0" y1="0.0" x2="245.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="345.0" y1="0.0" x2="345.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="445.0" y1="0.0" x2="445.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="5.0" top="2.0" width="245.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Descrizione</label>\n\t\t\t<label left="250.0" top="2.0" width="100.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Data inizio</label>\n\t\t\t<label left="350.0" top="2.0" width="100.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Data fine</label>\n\t\t\t<label left="450.0" top="2.0" width="100.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Listino</label>\n\t\t</band>\n    </pageHeader>\n    <details>\n        <band height="20.0" canGrow="True" isVisible="True">\n\t\t\t<field left="5.0" top="0" width="245.0" height="20.0" textAlign="AlignLeft">description</field>\n\t\t\t<field left="250.0" top="0" width="100.0" height="20.0" textAlign="AlignLeft">start_date</field>\n\t\t\t<field left="350.0" top="0" width="100.0" height="20.0" textAlign="AlignLeft">end_date</field>\n\t\t\t<field left="450.0" top="0" width="100.0" height="20.0" textAlign="AlignLeft" canGrow="True">price_list</field>\n\t\t\t<field left="100.0" top="20" width="64.0" height="64.0" textAlign="AlignHCenter" canGrow="True" isVisibleParameter="printImage">image</field>\n        </band>\n    </details>\n    <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Pagina:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.464+01	system	2026-12-07 21:05:05.464+01	system	0	15	D	item	en_US	ITEM	Item list report	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Items list report</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tdp.description,\n\tdp.sorting,\n    it.item_type,\n    it.item_id,\n    it.description,\n    it.customer_description,\n    it.is_salable,\n    it.sorting,\n    it.pos_row,\n    it.pos_column,\n    it.has_variants,\n    it.has_inventory_control,\n    it.has_delivered_control,\n    it.is_kit_part,\n    it.is_menu_part,\n    it.is_web_available,\n    it.web_sorting,\n    it.is_obsolete\nFROM item it\nJOIN department dp ON it.department_id = dp.department_id\n        </select>\n\t\t<where>it.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n\t\t\t<condition code="department" description="Department" type="str">dp.description</condition>\n\t\t\t<condition code="item_type" description="Item type" type="str">it.item_type</condition>\n            <condition code="description" description="Item description" type="str">it.description</condition>\n\t\t\t<condition code="salable" description="Salable" type="bool">it.is_salable</condition>\n\t\t\t<condition code="variants" description="Variants" type="bool">it.has_variants</condition>\n\t\t\t<condition code="inventory_control" description="Inventory control" type="bool">it.has_inventory_control</condition>\n\t\t\t<condition code="delivered_control" description="Delivered control" type="bool">it.has_delivered_control</condition>\n\t\t\t<condition code="kit_part" description="Kit part" type="bool">it.is_kit_part</condition>\n\t\t\t<condition code="menu_part" description="Menu part" type="bool">it.is_menu_part</condition>\n\t\t\t<condition code="web_available" description="Web available" type="bool">it.is_web_available</condition>\n\t\t\t<condition code="is_obsolete" description="Obsolete" type="bool">it.is_obsolete</condition>\n       \t</conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n\t\t<fieldName>department</fieldName>\n\t\t<fieldName>depsort</fieldName>\n        <fieldName>item_type</fieldName>\n        <fieldName>item</fieldName>\n\t\t<fieldName>description</fieldName>\n\t\t<fieldName>customer_description</fieldName>\n        <fieldName>is_salable</fieldName>\n        <fieldName>sorting</fieldName>\n\t\t<fieldName>pos_row</fieldName>\n\t\t<fieldName>pos_column</fieldName>\n\t\t<fieldName>has_variants</fieldName>\n\t\t<fieldName>has_inventory_control</fieldName>\n\t\t<fieldName>has_delivered_control</fieldName>\n\t\t<fieldName>is_kit_part</fieldName>\n\t\t<fieldName>is_menu_part</fieldName>\n\t\t<fieldName>is_web_available</fieldName>\n\t\t<fieldName>web_sorting</fieldName>\n\t\t<fieldName>is_obsolete</fieldName>\n    </columns>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Company:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Date:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">ITEM LIST REPORT</label>\n\t\t</band>\n\t\t<band height="20.0">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="80.0" y1="0.0" x2="80.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="100.0" y1="0.0" x2="100.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="320.0" y1="0.0" x2="320.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="350.0" y1="0.0" x2="350.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="380.0" y1="0.0" x2="380.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="410.0" y1="0.0" x2="410.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="440.0" y1="0.0" x2="440.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="470.0" y1="0.0" x2="470.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="500.0" y1="0.0" x2="500.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="530.0" y1="0.0" x2="530.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n            <label left="5.0" top="2.0" width="80.0" height="20.0" fontWeight="Bold">Department</label>\n\t\t\t<label left="80.0" top="2.0" width="20.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">IT</label>\n\t\t\t<label left="105.0" top="2.0" width="215.0" height="20.0" fontWeight="Bold">Item</label>\n\t\t\t<label left="320.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">SL</label>\n\t\t\t<label left="350.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">VN</label>\n\t\t\t<label left="380.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">IC</label>\n\t\t\t<label left="410.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">DC</label>\n\t\t\t<label left="440.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">KP</label>\n\t\t\t<label left="470.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">MP</label>\n\t\t\t<label left="500.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">WA</label>\n\t\t\t<label left="530.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">OB</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <group field="depsort" reverse="False">\n\t\t\t<groupFooter>\n\t\t\t\t<band height="5.0">\n\t\t\t\t\t<line x1="5.0" y1="0.0" x2="560.0" y2="0.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n\t\t<group field="description" reverse="False"> <!-- only for sorting -->\n        </group>\n    </groups>\n    <details>\n        <band height="17.0" canGrow="True" isVisible="True">\n\t\t\t<field left="5.0" top="0.0" width="80.0" height="15.0" suppressRepeated="True">department</field>\n\t\t\t<field left="80.0" top="0.0" width="20.0" height="15.0" textAlign="AlignHCenter">item_type</field>\n\t\t\t<field left="105.0" top="0.0" width="215.0" height="15.0" canGrow="True">description</field>\n\t\t\t<field left="320.0" top="0.0" width="30.0" height="15.0" fontSize="10" textAlign="AlignCenter">is_salable</field>\n\t\t\t<field left="350.0" top="0.0" width="30.0" height="15.0" fontSize="10" textAlign="AlignCenter">has_variants</field>\n\t\t\t<field left="380.0" top="0.0" width="30.0" height="15.0" fontSize="10" textAlign="AlignCenter">has_inventory_control</field>\n\t\t\t<field left="410.0" top="0.0" width="30.0" height="15.0" fontSize="10" textAlign="AlignCenter">has_delivered_control</field>\n\t\t\t<field left="440.0" top="0.0" width="30.0" height="15.0" fontSize="10" textAlign="AlignCenter">is_kit_part</field>\n\t\t\t<field left="470.0" top="0.0" width="30.0" height="15.0" fontSize="10" textAlign="AlignCenter">is_menu_part</field>\n\t\t\t<field left="500.0" top="0.0" width="30.0" height="15.0" fontSize="10" textAlign="AlignCenter">is_web_available</field>\n\t\t\t<field left="530.0" top="0.0" width="30.0" height="15.0" fontSize="10" textAlign="AlignCenter">is_obsolete</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="40.0">\n\t\t\t<rectangle left="400.0" top="5.0" width="160.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="402.0" y1="26.0" x2="561.0" y2="26.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="7.0" x2="561.0" y2="27.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="420.0" top="10.0" width="80.0" height="15.0" fontWeight="Bold">Total items:</label>\n\t\t\t<summary function="count"  onRelatedField="item" left="500.0" top="10.0" width="30.0" height="15.0" textAlign="AlignRight" fontWeight="Bold"></summary>\n\t\t\t<label left="5.0" top="5.0" width="150.0" height="10.0" fontItalic="True" fontSize="6">IT = Item type</label>\n\t\t\t<label left="5.0" top="13.0" width="150.0" height="10.0" fontItalic="True" fontSize="6">SL = Salable</label>\n\t\t\t<label left="5.0" top="21.0" width="150.0" height="10.0" fontItalic="True" fontSize="6">VN = Variants</label>\n\t\t\t<label left="85.0" top="5.0" width="150.0" height="10.0" fontItalic="True" fontSize="6">IC = Inventory control</label>\n\t\t\t<label left="85.0" top="13.0" width="150.0" height="10.0" fontItalic="True" fontSize="6">DC = Delivered control</label>\n\t\t\t<label left="85.0" top="21.0" width="150.0" height="10.0" fontItalic="True" fontSize="6">KP = Kit part</label>\n\t\t\t<label left="200.0" top="5.0" width="150.0" height="10.0" fontItalic="True" fontSize="6">MP = Menu part</label>\n\t\t\t<label left="200.0" top="13.0" width="150.0" height="10.0" fontItalic="True" fontSize="6">WA = Web available</label>\n\t\t\t<label left="200.0" top="21.0" width="150.0" height="10.0" fontItalic="True" fontSize="6">OB = Obsolete</label>\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Page:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.467+01	system	2026-12-07 21:05:05.467+01	system	0	16	D	item	it_IT	ITEM	Stampa elenco articoli	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa lista articoli</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tit.department_id,\n\tdp.description,\n\tdp.sorting,\n    CASE WHEN it.item_type = 'I' THEN 'A' ELSE it.item_type END,\n    it.item_id,\n    it.description,\n    it.customer_description,\n    it.is_salable,\n    it.sorting,\n    it.pos_row,\n    it.pos_column,\n    it.has_variants,\n    it.has_inventory_control,\n    it.has_delivered_control,\n    it.is_kit_part,\n    it.is_menu_part,\n    it.is_web_available,\n    it.web_sorting,\n    it.is_obsolete\nFROM item it\nJOIN department dp ON it.department_id = dp.department_id\n        </select>\n\t\t<where>it.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n\t\t\t<condition code="department" description="Reparto" type="int" reference="departmentList">it.department_id</condition>\n\t\t\t<condition code="department_description" description="Descrizione reparto" type="str">dp.description</condition>\n\t\t\t<condition code="item_type" description="Tipo articolo" type="str">it.item_type</condition>\n            <condition code="description" description="Descrizione articolo" type="str">it.description</condition>\n\t\t\t<condition code="salable" description="Vendibile" type="bool">it.is_salable</condition>\n\t\t\t<condition code="variants" description="Varianti" type="bool">it.has_variants</condition>\n\t\t\t<condition code="inventory_control" description="Controllo esistenza" type="bool">it.has_inventory_control</condition>\n\t\t\t<condition code="delivered_control" description="Controllo consegnato" type="bool">it.has_delivered_control</condition>\n\t\t\t<condition code="kit_part" description="Componente kiy" type="bool">it.is_kit_part</condition>\n\t\t\t<condition code="menu_part" description="Componente menù" type="bool">it.is_menu_part</condition>\n\t\t\t<condition code="web_available" description="Disponibile sul web" type="bool">it.is_web_available</condition>\n\t\t\t<condition code="is_obsolete" description="Obsoleto" type="bool">it.is_obsolete</condition>\n       \t</conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n\t\t<fieldName>department</fieldName>\n\t\t<fieldName>department_description</fieldName>\n\t\t<fieldName>depsort</fieldName>\n        <fieldName>item_type</fieldName>\n        <fieldName>item</fieldName>\n\t\t<fieldName>description</fieldName>\n\t\t<fieldName>customer_description</fieldName>\n        <fieldName>is_salable</fieldName>\n        <fieldName>sorting</fieldName>\n\t\t<fieldName>pos_row</fieldName>\n\t\t<fieldName>pos_column</fieldName>\n\t\t<fieldName>has_variants</fieldName>\n\t\t<fieldName>has_inventory_control</fieldName>\n\t\t<fieldName>has_delivered_control</fieldName>\n\t\t<fieldName>is_kit_part</fieldName>\n\t\t<fieldName>is_menu_part</fieldName>\n\t\t<fieldName>is_web_available</fieldName>\n\t\t<fieldName>web_sorting</fieldName>\n\t\t<fieldName>is_obsolete</fieldName>\n    </columns>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Azienda:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Data:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">STAMPA ELENCO ARTICOLI</label>\n\t\t</band>\n\t\t<band height="20.0">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="80.0" y1="0.0" x2="80.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="100.0" y1="0.0" x2="100.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="320.0" y1="0.0" x2="320.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="350.0" y1="0.0" x2="350.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="380.0" y1="0.0" x2="380.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="410.0" y1="0.0" x2="410.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="440.0" y1="0.0" x2="440.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="470.0" y1="0.0" x2="470.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="500.0" y1="0.0" x2="500.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="530.0" y1="0.0" x2="530.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n            <label left="5.0" top="2.0" width="80.0" height="20.0" fontWeight="Bold">Reparto</label>\n\t\t\t<label left="80.0" top="2.0" width="20.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">TA</label>\n\t\t\t<label left="105.0" top="2.0" width="215.0" height="20.0" fontWeight="Bold">Articolo</label>\n\t\t\t<label left="320.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">VN</label>\n\t\t\t<label left="350.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">VR</label>\n\t\t\t<label left="380.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">CE</label>\n\t\t\t<label left="410.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">CC</label>\n\t\t\t<label left="440.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">CK</label>\n\t\t\t<label left="470.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">CM</label>\n\t\t\t<label left="500.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">DW</label>\n\t\t\t<label left="530.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">OB</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <group field="depsort" reverse="False">\n\t\t\t<groupFooter>\n\t\t\t\t<band height="5.0">\n\t\t\t\t\t<line x1="5.0" y1="0.0" x2="560.0" y2="0.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n\t\t<group field="description" reverse="False"> <!-- only for sorting -->\n        </group>\n    </groups>\n\t\t<details>\n    \t\t<band height="17.0" canGrow="True" isVisible="True">\n\t\t\t\t<field left="5.0" top="0.0" width="80.0" height="15.0" suppressRepeated="True">department_description</field>\n\t\t\t\t<field left="80.0" top="0.0" width="20.0" height="15.0" textAlign="AlignHCenter">item_type</field>\n\t\t\t\t<field left="105.0" top="0.0" width="215.0" height="15.0" canGrow="True">description</field>\n\t\t\t\t<field left="320.0" top="0.0" width="30.0" height="15.0" fontSize="10" textAlign="AlignCenter">is_salable</field>\n\t\t\t\t<field left="350.0" top="0.0" width="30.0" height="15.0" fontSize="10" textAlign="AlignCenter">has_variants</field>\n\t\t\t\t<field left="380.0" top="0.0" width="30.0" height="15.0" fontSize="10" textAlign="AlignCenter">has_inventory_control</field>\n\t\t\t\t<field left="410.0" top="0.0" width="30.0" height="15.0" fontSize="10" textAlign="AlignCenter">has_delivered_control</field>\n\t\t\t\t<field left="440.0" top="0.0" width="30.0" height="15.0" fontSize="10" textAlign="AlignCenter">is_kit_part</field>\n\t\t\t\t<field left="470.0" top="0.0" width="30.0" height="15.0" fontSize="10" textAlign="AlignCenter">is_menu_part</field>\n\t\t\t\t<field left="500.0" top="0.0" width="30.0" height="15.0" fontSize="10" textAlign="AlignCenter">is_web_available</field>\n\t\t\t\t<field left="530.0" top="0.0" width="30.0" height="15.0" fontSize="10" textAlign="AlignCenter">is_obsolete</field>\n        \t</band>\n    \t</details>\n\t<reportFooter>\n\t\t<band height="40.0">\n\t\t\t<rectangle left="400.0" top="5.0" width="160.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="402.0" y1="26.0" x2="561.0" y2="26.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="7.0" x2="561.0" y2="27.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="420.0" top="10.0" width="80.0" height="15.0" fontWeight="Bold">Articoli totali:</label>\n\t\t\t<summary function="count"  onRelatedField="item" left="500.0" top="10.0" width="30.0" height="15.0" textAlign="AlignRight" fontWeight="Bold"></summary>\n\t\t\t<label left="5.0" top="5.0" width="150.0" height="10.0" fontItalic="True" fontSize="6">TA = Tipo articolo</label>\n\t\t\t<label left="5.0" top="13.0" width="150.0" height="10.0" fontItalic="True" fontSize="6">VN = Vendibile</label>\n\t\t\t<label left="5.0" top="21.0" width="150.0" height="10.0" fontItalic="True" fontSize="6">VR = Varianti</label>\n\t\t\t<label left="85.0" top="5.0" width="150.0" height="10.0" fontItalic="True" fontSize="6">CE = Controllo esistenza</label>\n\t\t\t<label left="85.0" top="13.0" width="150.0" height="10.0" fontItalic="True" fontSize="6">CC = Controllo consegnato</label>\n\t\t\t<label left="85.0" top="21.0" width="150.0" height="10.0" fontItalic="True" fontSize="6">CK = Componente kit</label>\n\t\t\t<label left="200.0" top="5.0" width="150.0" height="10.0" fontItalic="True" fontSize="6">CM = Componente menu</label>\n\t\t\t<label left="200.0" top="13.0" width="150.0" height="10.0" fontItalic="True" fontSize="6">DW = Disponibile sul web</label>\n\t\t\t<label left="200.0" top="21.0" width="150.0" height="10.0" fontItalic="True" fontSize="6">OB = Obsoleto</label>\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Pagina:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.47+01	system	2026-12-07 21:05:05.47+01	system	0	17	D	item_detail	en_US	ITEM	Item list detail report	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Items list detail report</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nWITH cte AS (\n-- item\nSELECT\n\tit.company_id \t\t\t\tAS company,\n\tit.item_id \t\t\t\t\tAS item,\n\t0 \t\t\t\t\t\t\tAS row_type,\n\tdp.description \t\t\t\tAS department_description,\n\tdp.sorting\t\t\t\t\tAS depsort,\n    it.item_type \t\t\t\tAS item_type,\n    it.description \t\t\t\tAS item_description,\n    it.customer_description \tAS item_customer_description,\n    it.is_salable \t\t\t\tAS salable,\n    it.sorting \t\t\t\t\tAS sorting,\n    it.pos_row \t\t\t\t\tAS pos_row,\n    it.pos_column \t\t\t\tAS pos_column,\n    it.has_variants \t\t\tAS variants,\n    it.has_inventory_control \tAS inventory_control,\n    it.has_delivered_control \tAS delivered_control,\n    it.is_kit_part \t\t\t\tAS kit_part,\n    it.is_menu_part \t\t\tAS menu_part,\n    it.is_web_available \t\tAS web_available,\n    it.web_sorting \t\t\t\tAS web_sorting,\n    it.is_obsolete \t\t\t\tAS obsolete,\n\tNull \t\t\t\t\t\tAS variant_description,\n\t0.0 \t\t\t\t\t\tAS variant_price_delta,\n\tNull \t\t\t\t\t\tAS kit_part_description,\n\t0 \t\t\t\t\t\t\tAS kit_part_quantity,\n\tNull \t\t\t\t\t\tAS menu_part_description,\n\t0 \t\t\t\t\t\t\tAS menu_part_quantity,\n\tNull \t\t\t\t\t\tAS price_list_description,\n\t0.0 \t\t\t\t\t\tAS price_list_price\nFROM item it\nJOIN department dp ON it.department_id = dp.department_id\nUNION\n-- variants\nSELECT  \n\tit.company_id \t\t\t\tAS company,\n\tiv.item_id \t\t\t\t\tAS item,\n\t1 \t\t\t\t\t\t\tAS row_type,\n    dp.description \t\t\t\tAS department_description,\n\tdp.sorting\t\t\t\t\tAS depsort,\n\tNull \t\t\t\t\t\tAS item_type,\n    it.description\t\t\t\tAS item_description,\n    Null \t\t\t\t\t\tAS item_customer_description,\n    Null \t\t\t\t\t\tAS salable,\n    Null \t\t\t\t\t\tAS sorting,\n    Null \t\t\t\t\t\tAS pos_row,\n    Null \t\t\t\t\t\tAS pos_column,\n    Null \t\t\t\t\t\tAS variants,\n    Null \t\t\t\t\t\tAS inventory_control,\n    Null \t\t\t\t\t\tAS delivered_control,\n    Null \t\t\t\t\t\tAS kit_part,\n    Null \t\t\t\t\t\tAS menu_part,\n    Null \t\t\t\t\t\tAS web_available,\n    Null \t\t\t\t\t\tAS web_sorting,\n    Null \t\t\t\t\t\tAS obsolete,\n\tiv.variant_description \t\tAS variant_description,\n\tiv.price_delta \t\t\t\tAS price_delta,\n\tNull \t\t\t\t\t\tAS kit_part_description,\n\t0 \t\t\t\t\t\t\tAS kit_part_quantity,\n\tNull \t\t\t\t\t\tAS menu_part_description,\n\t0 \t\t\t\t\t\t\tAS menu_part_quantity,\n\tNull \t\t\t\t\t\tAS price_list_description,\n\t0.0 \t\t\t\t\t\tAS price_list_price\nFROM item_variant iv\nJOIN item it ON iv.item_id = it.item_id\nJOIN department dp ON it.department_id = dp.department_id\nUNION\n-- kit part\nSELECT  \n\tit.company_id \t\t\t\tAS company,\n\tkp.item_id \t\t\t\t\tAS item,\n\t2 \t\t\t\t\t\t\tAS row_type,\n    dp.description \t\t\t\tAS department_description,\n\tdp.sorting\t\t\t\t\tAS depsort,\n\tNull \t\t\t\t\t\tAS item_type,\n    it.description\t\t\t\tAS item_description,\n    Null \t\t\t\t\t\tAS item_customer_description,\n    Null \t\t\t\t\t\tAS salable,\n    Null \t\t\t\t\t\tAS sorting,\n    Null \t\t\t\t\t\tAS pos_row,\n    Null \t\t\t\t\t\tAS pos_column,\n    Null \t\t\t\t\t\tAS variants,\n    Null \t\t\t\t\t\tAS inventory_control,\n    Null \t\t\t\t\t\tAS delivered_control,\n    Null \t\t\t\t\t\tAS kit_part,\n    Null \t\t\t\t\t\tAS menu_part,\n    Null \t\t\t\t\t\tAS web_available,\n    Null \t\t\t\t\t\tAS web_sorting,\n    Null \t\t\t\t\t\tAS obsolete,\n\tNull \t\t\t\t\t\tAS variant_description,\n\t0.0 \t\t\t\t\t\tAS price_delta,\n\tkpi.description \t\t\tAS kit_part_description,\n\tkp.quantity \t\t\t\tAS kit_part_quantity,\n\tNull \t\t\t\t\t\tAS menu_part_description,\n\t0 \t\t\t\t\t\t\tAS menu_part_quantity,\n\tNull \t\t\t\t\t\tAS price_list_description,\n\t0.0 \t\t\t\t\t\tAS price_list_price\nFROM item_part kp\nJOIN item kpi ON kp.part_id = kpi.item_id\nJOIN item it ON kp.item_id = it.item_id\nJOIN department dp ON it.department_id = dp.department_id\nWHERE kp.item_type = 'K'\nUNION\n-- menu part\nSELECT \n\tit.company_id \t\t\t\tAS company,\n\tmp.item_id \t\t\t\t\tAS item,\n\t3 \t\t\t\t\t\t\tAS row_type,\n    dp.description \t\t\t\tAS department_description,\n\tdp.sorting\t\t\t\t\tAS depsort,\n\tNull \t\t\t\t\t\tAS item_type,\n    it.description\t\t\t\tAS item_description,\n    Null \t\t\t\t\t\tAS item_customer_description,\n    Null \t\t\t\t\t\tAS salable,\n    Null \t\t\t\t\t\tAS sorting,\n    Null \t\t\t\t\t\tAS pos_row,\n    Null \t\t\t\t\t\tAS pos_column,\n    Null \t\t\t\t\t\tAS variants,\n    Null \t\t\t\t\t\tAS inventory_control,\n    Null \t\t\t\t\t\tAS delivered_control,\n    Null \t\t\t\t\t\tAS kit_part,\n    Null \t\t\t\t\t\tAS menu_part,\n    Null \t\t\t\t\t\tAS web_available,\n    Null \t\t\t\t\t\tAS web_sorting,\n    Null \t\t\t\t\t\tAS obsolete,\n\tNull \t\t\t\t\t\tAS variant_description,\n\t0.0 \t\t\t\t\t\tAS price_delta,\n\tNull \t\t\t\t\t\tAS kit_part_description,\n\t0 \t\t\t\t\t\t\tAS kit_part_quantity,\n\tmpi.description \t\t\tAS menu_part_description,\n\tmp.quantity \t\t\t\tAS menu_part_quantity,\n\tNull \t\t\t\t\t\tAS price_list_description,\n\t0.0 \t\t\t\t\t\tAS price_list_price\nFROM item_part mp\nJOIN item mpi ON mp.part_id = mpi.item_id\nJOIN item it ON mp.item_id = it.item_id\nJOIN department dp ON it.department_id = dp.department_id\nWHERE mp.item_type = 'M'\nUNION\n-- price list\nSELECT  \n\tit.company_id \t\t\t\tAS company,\n\tpld.item_id \t\t\t\tAS item,\n\t4 \t\t\t\t\t\t\tAS row_type,\n    dp.description \t\t\t\tAS department_description,\n\tdp.sorting\t\t\t\t\tAS depsort,\n\tNull \t\t\t\t\t\tAS item_type,\n    it.description\t\t\t\tAS item_description,\n    Null \t\t\t\t\t\tAS item_customer_description,\n    Null \t\t\t\t\t\tAS salable,\n    Null \t\t\t\t\t\tAS sorting,\n    Null \t\t\t\t\t\tAS pos_row,\n    Null \t\t\t\t\t\tAS pos_column,\n    Null \t\t\t\t\t\tAS variants,\n    Null \t\t\t\t\t\tAS inventory_control,\n    Null \t\t\t\t\t\tAS delivered_control,\n    Null \t\t\t\t\t\tAS kit_part,\n    Null \t\t\t\t\t\tAS menu_part,\n    Null \t\t\t\t\t\tAS web_available,\n    Null \t\t\t\t\t\tAS web_sorting,\n    Null \t\t\t\t\t\tAS obsolete,\n\tNull \t\t\t\t\t\tAS variant_description,\n\t0.0 \t\t\t\t\t\tAS price_delta,\n\tNull \t\t\t\t\t\tAS kit_part_description,\n\t0 \t\t\t\t\t\t\tAS kit_part_quantity,\n\tNull \t\t\t\t\t\tAS menu_part_description,\n\t0 \t\t\t\t\t\t\tAS menu_part_quantity,\n\tpl.description \t\t\t\tAS price_list_description,\n\tpld.price \t\t\t\t\tAS price_list_price\nFROM price_list_item pld\nJOIN price_list pl ON pl.price_list_id = pld.price_list_id\nJOIN item it ON pld.item_id = it.item_id\nJOIN department dp ON it.department_id = dp.department_id)\nSELECT * FROM cte\n\t\t</select>\n\t\t<where>cte.company = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n\t\t\t<condition code="department" description="Department" type="str">cte.department_description</condition>\n\t\t\t<condition code="item_type" description="Item type" type="str">cte.item_type</condition>\n            <condition code="description" description="Item description" type="str">cte.item_description</condition>\n\t\t\t<condition code="salable" description="Salable" type="bool">cte.salable</condition>\n\t\t\t<condition code="variants" description="Variants" type="bool">cte.variants</condition>\n\t\t\t<condition code="inventory_control" description="Inventory control" type="bool">cte.inventory_control</condition>\n\t\t\t<condition code="delivered_control" description="Delivered control" type="bool">cte.delivered_control</condition>\n\t\t\t<condition code="kit_part" description="Kit part" type="bool">cte.kit_part</condition>\n\t\t\t<condition code="menu_part" description="Menu part" type="bool">cte.menu_part</condition>\n\t\t\t<condition code="web_available" description="Web available" type="bool">cte.web_available</condition>\n\t\t\t<condition code="is_obsolete" description="Obsolete" type="bool">cte.obsolete</condition>\n       \t</conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n\t\t<fieldName>company</fieldName>\n\t\t<fieldName>item</fieldName>\n\t\t<fieldName>row_type</fieldName>\n\t\t<fieldName>department</fieldName>\n\t\t<fieldName>depsort</fieldName>\n       \t<fieldName>item_type</fieldName>\n\t\t<fieldName>item_description</fieldName>\n\t\t<fieldName>item_customer_description</fieldName>\n       \t<fieldName>is_salable</fieldName>\n       \t<fieldName>sorting</fieldName>\n\t\t<fieldName>pos_row</fieldName>\n\t\t<fieldName>pos_column</fieldName>\n\t\t<fieldName>has_variants</fieldName>\n\t\t<fieldName>has_inventory_control</fieldName>\n\t\t<fieldName>has_delivered_control</fieldName>\n\t\t<fieldName>is_kit_part</fieldName>\n\t\t<fieldName>is_menu_part</fieldName>\n\t\t<fieldName>is_web_available</fieldName>\n\t\t<fieldName>web_sorting</fieldName>\n\t\t<fieldName>is_obsolete</fieldName>\n\t\t<fieldName>variant_description</fieldName>\n\t\t<fieldName>variant_price_delta</fieldName>\n\t\t<fieldName>kit_part_description</fieldName>\n\t\t<fieldName>kit_part_quantity</fieldName>\n\t\t<fieldName>menu_part_description</fieldName>\n\t\t<fieldName>menu_part_quantity</fieldName>\n\t\t<fieldName>price_list_description</fieldName>\n\t\t<fieldName>price_list_price</fieldName>\n    </columns>\n    <parameters>\n\t\t<parameter type="bool" id="printVariants" default="False">Print variants</parameter>\n\t\t<parameter type="bool" id="printKitParts" default="False">Print kit parts</parameter>\n\t\t<parameter type="bool" id="printMenuParts" default="False">Print menu parts</parameter>\n\t\t<parameter type="bool" id="printPrices" default="False">Print prices</parameter>\n    </parameters>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Company:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Date:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">ITEM LIST DETAIL REPORT</label>\n\t\t</band>\n\t\t<band height="20.0">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="80.0" y1="0.0" x2="80.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="100.0" y1="0.0" x2="100.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="320.0" y1="0.0" x2="320.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="350.0" y1="0.0" x2="350.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="380.0" y1="0.0" x2="380.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="410.0" y1="0.0" x2="410.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="440.0" y1="0.0" x2="440.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="470.0" y1="0.0" x2="470.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="500.0" y1="0.0" x2="500.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="530.0" y1="0.0" x2="530.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n            <label left="5.0" top="2.0" width="80.0" height="20.0" fontWeight="Bold">Department</label>\n\t\t\t<label left="80.0" top="2.0" width="20.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">IT</label>\n\t\t\t<label left="105.0" top="2.0" width="215.0" height="20.0" fontWeight="Bold">Item</label>\n\t\t\t<label left="320.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">SL</label>\n\t\t\t<label left="350.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">VN</label>\n\t\t\t<label left="380.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">IC</label>\n\t\t\t<label left="410.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">DC</label>\n\t\t\t<label left="440.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">KP</label>\n\t\t\t<label left="470.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">MP</label>\n\t\t\t<label left="500.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">WA</label>\n\t\t\t<label left="530.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">OB</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n\t\t<!-- groups are nested -->\n\t\t<group field="depsort" reverse="False">\n\t\t\t<groupFooter>\n\t\t\t\t<band height="5.0">\n\t\t\t\t\t<line x1="5.0" y1="0.0" x2="560.0" y2="0.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n        <group field="item_description" reverse="False">\n\t\t\t <groupHeader>\n\t\t\t\t<band height="12.0" canGrow="True" isVisible="True">\n\t\t\t\t\t<field left="5.0" top="0.0" width="80.0" height="12.0" suppressRepeated="True">department</field>\n\t\t\t\t\t<field left="80.0" top="0.0" width="20.0" height="12.0" textAlign="AlignHCenter">item_type</field>\n\t\t\t\t\t<field left="105.0" top="0.0" width="215.0" height="12.0" canGrow="True">item_description</field>\n\t\t\t\t\t<field left="320.0" top="0.0" width="30.0" height="12.0" fontSize="10" textAlign="AlignCenter">is_salable</field>\n\t\t\t\t\t<field left="350.0" top="0.0" width="30.0" height="12.0" fontSize="10" textAlign="AlignCenter">has_variants</field>\n\t\t\t\t\t<field left="380.0" top="0.0" width="30.0" height="12.0" fontSize="10" textAlign="AlignCenter">has_inventory_control</field>\n\t\t\t\t\t<field left="410.0" top="0.0" width="30.0" height="12.0" fontSize="10" textAlign="AlignCenter">has_delivered_control</field>\n\t\t\t\t\t<field left="440.0" top="0.0" width="30.0" height="12.0" fontSize="10" textAlign="AlignCenter">is_kit_part</field>\n\t\t\t\t\t<field left="470.0" top="0.0" width="30.0" height="12.0" fontSize="10" textAlign="AlignCenter">is_menu_part</field>\n\t\t\t\t\t<field left="500.0" top="0.0" width="30.0" height="12.0" fontSize="10" textAlign="AlignCenter">is_web_available</field>\n\t\t\t\t\t<field left="530.0" top="0.0" width="30.0" height="12.0" fontSize="10" textAlign="AlignCenter">is_obsolete</field>\n        \t\t</band>\n\t\t\t</groupHeader>\n\t\t</group>\n\t\t<group field="row_type" reverse="False">\n\t\t\t<groupHeader>\n\t\t\t\t<band height="10.0">\n\t\t\t\t\t<execute trigger="Before">\nband.isVisible = True\nif record['row_type'] == 1 and report.parameter['printVariants'] == True:\n\tband[0].value = 'Variants/price delta:'\nelif record['row_type'] == 2 and report.parameter['printKitParts'] == True:\n\tband[0].value = 'Kit parts/quantity:'\nelif record['row_type'] == 3 and report.parameter['printMenuParts'] == True:\n\tband[0].value = 'Menu parts/quantity:'\nelif record['row_type'] == 4 and report.parameter['printPrices'] == True:\n\tband[0].value = 'Price list/price:'\nelse:\n\tband.isVisible = False\n\t\t\t\t\t</execute>\n\t\t\t\t\t<label left="110.0" top="0.0" width="300.0" height="10.0" fontWeight="Bold">replaced text</label>\n\t\t\t\t</band>\n\t\t\t</groupHeader>\n\t\t</group>\n    </groups>\n    <details>\n\t\t<!-- variants -->\n        <band height="10.0" canGrow="True" isVisible="True">\n\t\t\t<execute trigger="Before">\nif record['row_type'] == 1 and report.parameter['printVariants'] == True:\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<field left="115.0" top="0.0" width="135.0" height="10.0" fontSize="6">variant_description</field>\n\t\t\t<field left="250.0" top="0.0" width="50.0" height="10.0" fontSize="6" textAlign="AlignRight" format="currency">variant_price_delta</field>\n        </band>\n\t\t<!-- kip part -->\n\t\t<band height="10.0" canGrow="True" isVisible="True">\n\t\t\t<execute trigger="Before">\nif record['row_type'] == 2 and report.parameter['printKitParts'] == True:\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<field left="115.0" top="0.0" width="135.0" height="10.0" fontSize="6">kit_part_description</field>\n\t\t\t<field left="250.0" top="0.0" width="50.0" height="10.0" fontSize="6" textAlign="AlignRight" format="quantity">kit_part_quantity</field>\n        </band>\n\t\t<!-- menu part -->\n\t\t<band height="10.0" canGrow="True" isVisible="True">\n\t\t\t<execute trigger="Before">\nif record['row_type'] == 3 and report.parameter['printMenuParts'] == True:\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<field left="115.0" top="0.0" width="135.0" height="10.0" fontSize="6">menu_part_description</field>\n\t\t\t<field left="250.0" top="0.0" width="50.0" height="10.0" fontSize="6" textAlign="AlignRight" format="quantity">menu_part_quantity</field>\n        </band>\n\t\t<!-- price list -->\n\t\t<band height="10.0" canGrow="True" isVisible="True">\n\t\t\t<execute trigger="Before">\nif record['row_type'] == 4 and report.parameter['printPrices'] == True:\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<field left="115.0" top="0.0" width="135.0" height="10.0" fontSize="6">price_list_description</field>\n\t\t\t<field left="250.0" top="0.0" width="50.0" height="10.0" fontSize="6" textAlign="AlignRight" format="currency">price_list_price</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="40.0">\n\t\t\t<rectangle left="400.0" top="5.0" width="160.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="402.0" y1="26.0" x2="561.0" y2="26.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="7.0" x2="561.0" y2="27.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="420.0" top="10.0" width="80.0" height="15.0" fontWeight="Bold">Total items:</label>\n\t\t\t<summary function="count"  onRelatedField="item" left="500.0" top="10.0" width="30.0" height="15.0" textAlign="AlignRight" fontWeight="Bold"></summary>\n\t\t\t<label left="0.0" top="5.0" width="80.0" height="10.0" fontItalic="True" fontSize="6">IT = Item type</label>\n\t\t\t<label left="0.0" top="13.0" width="80.0" height="10.0" fontItalic="True" fontSize="6">SL = Salable</label>\n\t\t\t<label left="0.0" top="21.0" width="80.0" height="10.0" fontItalic="True" fontSize="6">VN = Variants</label>\n\t\t\t<label left="80.0" top="5.0" width="100.0" height="10.0" fontItalic="True" fontSize="6">IC = Inventory control</label>\n\t\t\t<label left="80.0" top="13.0" width="100.0" height="10.0" fontItalic="True" fontSize="6">DC = Delivered control</label>\n\t\t\t<label left="80.0" top="21.0" width="100.0" height="10.0" fontItalic="True" fontSize="6">KP = Kit part</label>\n\t\t\t<label left="200.0" top="5.0" width="100.0" height="10.0" fontItalic="True" fontSize="6">MP = Menu part</label>\n\t\t\t<label left="200.0" top="13.0" width="100.0" height="10.0" fontItalic="True" fontSize="6">WA = Web available</label>\n\t\t\t<label left="200.0" top="21.0" width="100.0" height="10.0" fontItalic="True" fontSize="6">OB = Obsolete</label>\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Page:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.472+01	system	2026-12-07 21:05:05.472+01	system	0	18	D	item_detail	it_IT	ITEM	Stampa elenco articoli dettagliata	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa elenco articoli dettagliata</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nWITH cte AS (\n-- item\nSELECT\n\tit.company_id \t\t\t\tAS company,\n\tit.item_id \t\t\t\t\tAS item,\n\t0 \t\t\t\t\t\t\tAS row_type,\n\tdp.description \t\t\t\tAS department_description,\n\tdp.sorting\t\t\t\t\tAS depsort,\n    it.item_type \t\t\t\tAS item_type,\n    it.description \t\t\t\tAS item_description,\n    it.customer_description \tAS item_customer_description,\n    it.is_salable \t\t\t\tAS salable,\n    it.sorting \t\t\t\t\tAS sorting,\n    it.pos_row \t\t\t\t\tAS pos_row,\n    it.pos_column \t\t\t\tAS pos_column,\n    it.has_variants \t\t\tAS variants,\n    it.has_inventory_control \tAS inventory_control,\n    it.has_delivered_control \tAS delivered_control,\n    it.is_kit_part \t\t\t\tAS kit_part,\n    it.is_menu_part \t\t\tAS menu_part,\n    it.is_web_available \t\tAS web_available,\n    it.web_sorting \t\t\t\tAS web_sorting,\n    it.is_obsolete \t\t\t\tAS obsolete,\n\tNull \t\t\t\t\t\tAS variant_description,\n\t0.0 \t\t\t\t\t\tAS variant_price_delta,\n\tNull \t\t\t\t\t\tAS kit_part_description,\n\t0 \t\t\t\t\t\t\tAS kit_part_quantity,\n\tNull \t\t\t\t\t\tAS menu_part_description,\n\t0 \t\t\t\t\t\t\tAS menu_part_quantity,\n\tNull \t\t\t\t\t\tAS price_list_description,\n\t0.0 \t\t\t\t\t\tAS price_list_price\nFROM item it\nJOIN department dp ON it.department_id = dp.department_id\nUNION\n-- variants\nSELECT  \n\tit.company_id \t\t\t\tAS company,\n\tiv.item_id \t\t\t\t\tAS item,\n\t1 \t\t\t\t\t\t\tAS row_type,\n    dp.description \t\t\t\tAS department_description,\n\tdp.sorting\t\t\t\t\tAS depsort,\n\tNull \t\t\t\t\t\tAS item_type,\n    it.description\t\t\t\tAS item_description,\n    Null \t\t\t\t\t\tAS item_customer_description,\n    Null \t\t\t\t\t\tAS salable,\n    Null \t\t\t\t\t\tAS sorting,\n    Null \t\t\t\t\t\tAS pos_row,\n    Null \t\t\t\t\t\tAS pos_column,\n    Null \t\t\t\t\t\tAS variants,\n    Null \t\t\t\t\t\tAS inventory_control,\n    Null \t\t\t\t\t\tAS delivered_control,\n    Null \t\t\t\t\t\tAS kit_part,\n    Null \t\t\t\t\t\tAS menu_part,\n    Null \t\t\t\t\t\tAS web_available,\n    Null \t\t\t\t\t\tAS web_sorting,\n    Null \t\t\t\t\t\tAS obsolete,\n\tiv.variant_description \t\tAS variant_description,\n\tiv.price_delta \t\t\t\tAS price_delta,\n\tNull \t\t\t\t\t\tAS kit_part_description,\n\t0 \t\t\t\t\t\t\tAS kit_part_quantity,\n\tNull \t\t\t\t\t\tAS menu_part_description,\n\t0 \t\t\t\t\t\t\tAS menu_part_quantity,\n\tNull \t\t\t\t\t\tAS price_list_description,\n\t0.0 \t\t\t\t\t\tAS price_list_price\nFROM item_variant iv\nJOIN item it ON iv.item_id = it.item_id\nJOIN department dp ON it.department_id = dp.department_id\nUNION\n-- kit part\nSELECT  \n\tit.company_id \t\t\t\tAS company,\n\tkp.item_id \t\t\t\t\tAS item,\n\t2 \t\t\t\t\t\t\tAS row_type,\n    dp.description \t\t\t\tAS department_description,\n\tdp.sorting\t\t\t\t\tAS depsort,\n\tNull \t\t\t\t\t\tAS item_type,\n    it.description\t\t\t\tAS item_description,\n    Null \t\t\t\t\t\tAS item_customer_description,\n    Null \t\t\t\t\t\tAS salable,\n    Null \t\t\t\t\t\tAS sorting,\n    Null \t\t\t\t\t\tAS pos_row,\n    Null \t\t\t\t\t\tAS pos_column,\n    Null \t\t\t\t\t\tAS variants,\n    Null \t\t\t\t\t\tAS inventory_control,\n    Null \t\t\t\t\t\tAS delivered_control,\n    Null \t\t\t\t\t\tAS kit_part,\n    Null \t\t\t\t\t\tAS menu_part,\n    Null \t\t\t\t\t\tAS web_available,\n    Null \t\t\t\t\t\tAS web_sorting,\n    Null \t\t\t\t\t\tAS obsolete,\n\tNull \t\t\t\t\t\tAS variant_description,\n\t0.0 \t\t\t\t\t\tAS price_delta,\n\tkpi.description \t\t\tAS kit_part_description,\n\tkp.quantity \t\t\t\tAS kit_part_quantity,\n\tNull \t\t\t\t\t\tAS menu_part_description,\n\t0 \t\t\t\t\t\t\tAS menu_part_quantity,\n\tNull \t\t\t\t\t\tAS price_list_description,\n\t0.0 \t\t\t\t\t\tAS price_list_price\nFROM item_part kp\nJOIN item kpi ON kp.part_id = kpi.item_id\nJOIN item it ON kp.item_id = it.item_id\nJOIN department dp ON it.department_id = dp.department_id\nWHERE kp.item_type = 'K'\nUNION\n-- menu part\nSELECT \n\tit.company_id \t\t\t\tAS company,\n\tmp.item_id \t\t\t\t\tAS item,\n\t3 \t\t\t\t\t\t\tAS row_type,\n    dp.description \t\t\t\tAS department_description,\n\tdp.sorting\t\t\t\t\tAS depsort,\n\tNull \t\t\t\t\t\tAS item_type,\n    it.description\t\t\t\tAS item_description,\n    Null \t\t\t\t\t\tAS item_customer_description,\n    Null \t\t\t\t\t\tAS salable,\n    Null \t\t\t\t\t\tAS sorting,\n    Null \t\t\t\t\t\tAS pos_row,\n    Null \t\t\t\t\t\tAS pos_column,\n    Null \t\t\t\t\t\tAS variants,\n    Null \t\t\t\t\t\tAS inventory_control,\n    Null \t\t\t\t\t\tAS delivered_control,\n    Null \t\t\t\t\t\tAS kit_part,\n    Null \t\t\t\t\t\tAS menu_part,\n    Null \t\t\t\t\t\tAS web_available,\n    Null \t\t\t\t\t\tAS web_sorting,\n    Null \t\t\t\t\t\tAS obsolete,\n\tNull \t\t\t\t\t\tAS variant_description,\n\t0.0 \t\t\t\t\t\tAS price_delta,\n\tNull \t\t\t\t\t\tAS kit_part_description,\n\t0 \t\t\t\t\t\t\tAS kit_part_quantity,\n\tmpi.description \t\t\tAS menu_part_description,\n\tmp.quantity \t\t\t\tAS menu_part_quantity,\n\tNull \t\t\t\t\t\tAS price_list_description,\n\t0.0 \t\t\t\t\t\tAS price_list_price\nFROM item_part mp\nJOIN item mpi ON mp.part_id = mpi.item_id\nJOIN item it ON mp.item_id = it.item_id\nJOIN department dp ON it.department_id = dp.department_id\nWHERE mp.item_type = 'M'\nUNION\n-- price list\nSELECT  \n\tit.company_id \t\t\t\tAS company,\n\tpld.item_id \t\t\t\tAS item,\n\t4 \t\t\t\t\t\t\tAS row_type,\n    dp.description \t\t\t\tAS department_description,\n\tdp.sorting\t\t\t\t\tAS depsort,\n\tNull \t\t\t\t\t\tAS item_type,\n    it.description\t\t\t\tAS item_description,\n    Null \t\t\t\t\t\tAS item_customer_description,\n    Null \t\t\t\t\t\tAS salable,\n    Null \t\t\t\t\t\tAS sorting,\n    Null \t\t\t\t\t\tAS pos_row,\n    Null \t\t\t\t\t\tAS pos_column,\n    Null \t\t\t\t\t\tAS variants,\n    Null \t\t\t\t\t\tAS inventory_control,\n    Null \t\t\t\t\t\tAS delivered_control,\n    Null \t\t\t\t\t\tAS kit_part,\n    Null \t\t\t\t\t\tAS menu_part,\n    Null \t\t\t\t\t\tAS web_available,\n    Null \t\t\t\t\t\tAS web_sorting,\n    Null \t\t\t\t\t\tAS obsolete,\n\tNull \t\t\t\t\t\tAS variant_description,\n\t0.0 \t\t\t\t\t\tAS price_delta,\n\tNull \t\t\t\t\t\tAS kit_part_description,\n\t0 \t\t\t\t\t\t\tAS kit_part_quantity,\n\tNull \t\t\t\t\t\tAS menu_part_description,\n\t0 \t\t\t\t\t\t\tAS menu_part_quantity,\n\tpl.description \t\t\t\tAS price_list_description,\n\tpld.price \t\t\t\t\tAS price_list_price\nFROM price_list_item pld\nJOIN price_list pl ON pl.price_list_id = pld.price_list_id\nJOIN item it ON pld.item_id = it.item_id\nJOIN department dp ON it.department_id = dp.department_id)\nSELECT * FROM cte\n\t\t</select>\n\t\t<where>cte.company = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n\t\t\t<condition code="department" description="Reparto" type="str">cte.department_description</condition>\n\t\t\t<condition code="item_type" description="Tipo articolo" type="str">cte.item_type</condition>\n            <condition code="description" description="Descrizionr articolo" type="str">cte.item_description</condition>\n\t\t\t<condition code="salable" description="Vendibile" type="bool">cte.salable</condition>\n\t\t\t<condition code="variants" description="Varianti" type="bool">cte.variants</condition>\n\t\t\t<condition code="inventory_control" description="Controllo esistenza" type="bool">cte.inventory_control</condition>\n\t\t\t<condition code="delivered_control" description="Controllo consegnato" type="bool">cte.delivered_control</condition>\n\t\t\t<condition code="kit_part" description="Componente kit" type="bool">cte.kit_part</condition>\n\t\t\t<condition code="menu_part" description="Componente menu" type="bool">cte.menu_part</condition>\n\t\t\t<condition code="web_available" description="Disponibile sul Web" type="bool">cte.web_available</condition>\n\t\t\t<condition code="is_obsolete" description="Obsoleto" type="bool">cte.obsolete</condition>\n       \t</conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n\t\t<fieldName>company</fieldName>\n\t\t<fieldName>item</fieldName>\n\t\t<fieldName>row_type</fieldName>\n\t\t<fieldName>department</fieldName>\n\t\t<fieldName>depsort</fieldName>\n       \t<fieldName>item_type</fieldName>\n\t\t<fieldName>item_description</fieldName>\n\t\t<fieldName>item_customer_description</fieldName>\n       \t<fieldName>is_salable</fieldName>\n       \t<fieldName>sorting</fieldName>\n\t\t<fieldName>pos_row</fieldName>\n\t\t<fieldName>pos_column</fieldName>\n\t\t<fieldName>has_variants</fieldName>\n\t\t<fieldName>has_inventory_control</fieldName>\n\t\t<fieldName>has_delivered_control</fieldName>\n\t\t<fieldName>is_kit_part</fieldName>\n\t\t<fieldName>is_menu_part</fieldName>\n\t\t<fieldName>is_web_available</fieldName>\n\t\t<fieldName>web_sorting</fieldName>\n\t\t<fieldName>is_obsolete</fieldName>\n\t\t<fieldName>variant_description</fieldName>\n\t\t<fieldName>variant_price_delta</fieldName>\n\t\t<fieldName>kit_part_description</fieldName>\n\t\t<fieldName>kit_part_quantity</fieldName>\n\t\t<fieldName>menu_part_description</fieldName>\n\t\t<fieldName>menu_part_quantity</fieldName>\n\t\t<fieldName>price_list_description</fieldName>\n\t\t<fieldName>price_list_price</fieldName>\n    </columns>\n    <parameters>\n\t\t<parameter type="bool" id="printVariants" default="False">Stampa varianti</parameter>\n\t\t<parameter type="bool" id="printKitParts" default="False">Stampa componenti kit</parameter>\n\t\t<parameter type="bool" id="printMenuParts" default="False">Stampa componenti menu</parameter>\n\t\t<parameter type="bool" id="printPrices" default="False">Stampa listini</parameter>\n    </parameters>\n\t<sorting>\n\t\t<sort field="department" reverse="False"></sort>\n\t\t<sort field="item_description" reverse="False"></sort>\n\t\t<sort field="web_sorting" reverse="False"></sort>\n\t\t<sort field="variant_description" reverse="False"></sort>\n\t\t<sort field="kit_part_description" reverse="False"></sort>\n\t\t<sort field="menu_part_description" reverse="False"></sort>\n\t\t<sort field="price_list_description" reverse="False"></sort>\n\t</sorting>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Azienda:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Data:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">STAMPA ELENCO ARTICOLI DETTAGLIATA</label>\n\t\t</band>\n\t\t<band height="20.0">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="80.0" y1="0.0" x2="80.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="100.0" y1="0.0" x2="100.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="320.0" y1="0.0" x2="320.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="350.0" y1="0.0" x2="350.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="380.0" y1="0.0" x2="380.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="410.0" y1="0.0" x2="410.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="440.0" y1="0.0" x2="440.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="470.0" y1="0.0" x2="470.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="500.0" y1="0.0" x2="500.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="530.0" y1="0.0" x2="530.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n            <label left="5.0" top="2.0" width="80.0" height="20.0" fontWeight="Bold">Reparto</label>\n\t\t\t<label left="80.0" top="2.0" width="20.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">TA</label>\n\t\t\t<label left="105.0" top="2.0" width="215.0" height="20.0" fontWeight="Bold">Articolo</label>\n\t\t\t<label left="320.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">VN</label>\n\t\t\t<label left="350.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">VR</label>\n\t\t\t<label left="380.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">CE</label>\n\t\t\t<label left="410.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">CC</label>\n\t\t\t<label left="440.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">CK</label>\n\t\t\t<label left="470.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">CM</label>\n\t\t\t<label left="500.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">DW</label>\n\t\t\t<label left="530.0" top="2.0" width="30.0" height="20.0" fontWeight="Bold" textAlign="AlignHCenter">OB</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n\t\t<!-- groups are nested -->\n\t\t<group field="depsort" reverse="False">\n\t\t\t<groupFooter>\n\t\t\t\t<band height="5.0">\n\t\t\t\t\t<line x1="5.0" y1="0.0" x2="560.0" y2="0.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n        <group field="item_description" reverse="False">\n\t\t\t <groupHeader>\n\t\t\t\t<band height="12.0" canGrow="True" isVisible="True">\n\t\t\t\t\t<field left="5.0" top="0.0" width="80.0" height="12.0" suppressRepeated="True">department</field>\n\t\t\t\t\t<field left="80.0" top="0.0" width="20.0" height="12.0" textAlign="AlignHCenter">item_type</field>\n\t\t\t\t\t<field left="105.0" top="0.0" width="215.0" height="12.0" canGrow="True">item_description</field>\n\t\t\t\t\t<field left="320.0" top="0.0" width="30.0" height="12.0" fontSize="10" textAlign="AlignCenter">is_salable</field>\n\t\t\t\t\t<field left="350.0" top="0.0" width="30.0" height="12.0" fontSize="10" textAlign="AlignCenter">has_variants</field>\n\t\t\t\t\t<field left="380.0" top="0.0" width="30.0" height="12.0" fontSize="10" textAlign="AlignCenter">has_inventory_control</field>\n\t\t\t\t\t<field left="410.0" top="0.0" width="30.0" height="12.0" fontSize="10" textAlign="AlignCenter">has_delivered_control</field>\n\t\t\t\t\t<field left="440.0" top="0.0" width="30.0" height="12.0" fontSize="10" textAlign="AlignCenter">is_kit_part</field>\n\t\t\t\t\t<field left="470.0" top="0.0" width="30.0" height="12.0" fontSize="10" textAlign="AlignCenter">is_menu_part</field>\n\t\t\t\t\t<field left="500.0" top="0.0" width="30.0" height="12.0" fontSize="10" textAlign="AlignCenter">is_web_available</field>\n\t\t\t\t\t<field left="530.0" top="0.0" width="30.0" height="12.0" fontSize="10" textAlign="AlignCenter">is_obsolete</field>\n        \t\t</band>\n\t\t\t</groupHeader>\n\t\t</group>\n\t\t<group field="row_type" reverse="False">\n\t\t\t<groupHeader>\n\t\t\t\t<band height="10.0">\n\t\t\t\t\t<execute trigger="Before">\nband.isVisible = True\nif record['row_type'] == 1 and report.parameter['printVariants'] == True:\n\tband[0].value = 'Varianti/variazione di prezzo:'\nelif record['row_type'] == 2 and report.parameter['printKitParts'] == True:\n\tband[0].value = 'Componente kit/quantità:'\nelif record['row_type'] == 3 and report.parameter['printMenuParts'] == True:\n\tband[0].value = 'Componente menu/quantità:'\nelif record['row_type'] == 4 and report.parameter['printPrices'] == True:\n\tband[0].value = 'Listino/prezzo:'\nelse:\n\tband.isVisible = False\n\t\t\t\t\t</execute>\n\t\t\t\t\t<label left="110.0" top="0.0" width="300.0" height="10.0" fontWeight="Bold">replaced text</label>\n\t\t\t\t</band>\n\t\t\t</groupHeader>\n\t\t</group>\n    </groups>\n    <details>\n\t\t<!-- variants -->\n        <band height="10.0" canGrow="True" isVisible="True">\n\t\t\t<execute trigger="Before">\nif record['row_type'] == 1 and report.parameter['printVariants'] == True:\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<field left="115.0" top="0.0" width="135.0" height="10.0" fontSize="6">variant_description</field>\n\t\t\t<field left="250.0" top="0.0" width="50.0" height="10.0" fontSize="6" textAlign="AlignRight" format="currency">variant_price_delta</field>\n        </band>\n\t\t<!-- kip part -->\n\t\t<band height="10.0" canGrow="True" isVisible="True">\n\t\t\t<execute trigger="Before">\nif record['row_type'] == 2 and report.parameter['printKitParts'] == True:\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<field left="115.0" top="0.0" width="135.0" height="10.0" fontSize="6">kit_part_description</field>\n\t\t\t<field left="250.0" top="0.0" width="50.0" height="10.0" fontSize="6" textAlign="AlignRight" format="quantity">kit_part_quantity</field>\n        </band>\n\t\t<!-- menu part -->\n\t\t<band height="10.0" canGrow="True" isVisible="True">\n\t\t\t<execute trigger="Before">\nif record['row_type'] == 3 and report.parameter['printMenuParts'] == True:\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<field left="115.0" top="0.0" width="135.0" height="10.0" fontSize="6">menu_part_description</field>\n\t\t\t<field left="250.0" top="0.0" width="50.0" height="10.0" fontSize="6" textAlign="AlignRight" format="quantity">menu_part_quantity</field>\n        </band>\n\t\t<!-- price list -->\n\t\t<band height="10.0" canGrow="True" isVisible="True">\n\t\t\t<execute trigger="Before">\nif record['row_type'] == 4 and report.parameter['printPrices'] == True:\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<field left="115.0" top="0.0" width="135.0" height="10.0" fontSize="6">price_list_description</field>\n\t\t\t<field left="250.0" top="0.0" width="50.0" height="10.0" fontSize="6" textAlign="AlignRight" format="currency">price_list_price</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="40.0">\n\t\t\t<rectangle left="400.0" top="5.0" width="160.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="402.0" y1="26.0" x2="561.0" y2="26.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="7.0" x2="561.0" y2="27.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="420.0" top="10.0" width="80.0" height="15.0" fontWeight="Bold">Totale articoli:</label>\n\t\t\t<summary function="count"  onRelatedField="item" left="500.0" top="10.0" width="30.0" height="15.0" textAlign="AlignRight" fontWeight="Bold"></summary>\n\t\t\t<label left="0.0" top="5.0" width="80.0" height="10.0" fontItalic="True" fontSize="6">TA = Tipo articolo</label>\n\t\t\t<label left="0.0" top="13.0" width="80.0" height="10.0" fontItalic="True" fontSize="6">VN = Vendibile</label>\n\t\t\t<label left="0.0" top="21.0" width="80.0" height="10.0" fontItalic="True" fontSize="6">VR = Varianti</label>\n\t\t\t<label left="80.0" top="5.0" width="100.0" height="10.0" fontItalic="True" fontSize="6">CE = Controllo esistenza</label>\n\t\t\t<label left="80.0" top="13.0" width="100.0" height="10.0" fontItalic="True" fontSize="6">CC = Controllo consegnato</label>\n\t\t\t<label left="80.0" top="21.0" width="100.0" height="10.0" fontItalic="True" fontSize="6">CK = Componente kit</label>\n\t\t\t<label left="200.0" top="5.0" width="100.0" height="10.0" fontItalic="True" fontSize="6">CM = Componente menu</label>\n\t\t\t<label left="200.0" top="13.0" width="100.0" height="10.0" fontItalic="True" fontSize="6">DW = Disponibile sul web</label>\n\t\t\t<label left="200.0" top="21.0" width="100.0" height="10.0" fontItalic="True" fontSize="6">OB = Obsoleto</label>\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Pagina:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.475+01	system	2026-12-07 21:05:05.475+01	system	0	19	D	price_list	en_US	PRICE_LIST	Price list report	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Price list report</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tpl.price_list_id,\n    pl.description,\n\td.description,\n\td.sorting,\n    pli.item_id,\n    it.description,\n    pli.price\nFROM price_list pl\nJOIN price_list_item pli ON pl.price_list_id = pli.price_list_id\nJOIN item it ON pli.item_id = it.item_id\nJOIN department d ON it.department_id = d.department_id\n        </select>\n\t\t<where>pl.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="id" description="Id" type="int">pl.price_list_id</condition>\n            <condition code="description" description="Description" type="str">pl.description</condition>\n\t\t\t<condition code="department" description="Department" type="str">d.description</condition>\n\t\t\t<condition code="id_item" description="Id item" type="int">pli.item_id</condition>\n            <condition code="item" description="Item" type="str">it.description</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n        <fieldName>id</fieldName>\n        <fieldName>description</fieldName>\n\t\t<fieldName>department</fieldName>\n\t\t<fieldName>depsort</fieldName>\n\t\t<fieldName>id_item</fieldName>\n        <fieldName>item</fieldName>\n        <fieldName>price</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Company:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Date:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">PRICE LIST REPORT</label>\n\t\t</band>\n\t\t<band height="20">\n\t\t\t<label left="0.0" top="0.0" width="60.0" height="20.0" fontWeight="Bold">Price list:</label>\n\t\t\t<field left="70.0" top="0.0" width="300.0" height="20.0">description</field>\n\t\t</band>\n\t\t<band height="20.0">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="120.0" y1="0.0" x2="120.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="480.0" y1="0.0" x2="480.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n           \t<label left="10.0" top="2.0" width="110.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Department</label>\n\t\t\t<label left="130.0" top="2.0" width="270.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Item</label>\n           \t<label left="400.0" top="2.0" width="150.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Price</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="id" reverse="False"><!-- price list group -->\n\t\t\t<groupFooter>\n\t\t\t\t<band height="30.0" newPageAfter="True">\n\t\t\t\t\t<rectangle left="455.0" top="5.0" width="105.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<line x1="457.0" y1="26.0" x2="561.0" y2="26.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t\t\t<line x1="561.0" y1="7.0" x2="561.0" y2="27.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t\t\t<label left="460.0" top="10.0" width="80.0" height="15.0" fontWeight="Bold">Total items:</label>\n\t\t\t\t\t<summary function="count" left="510.0" top="10.0" width="30.0" height="15.0" textAlign="AlignRight" fontWeight="Bold">item_id</summary>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n\t\t<group field="depsort" reverse="False"><!-- department group -->\n\t\t\t<groupFooter>\n\t\t\t\t<band height="5.0">\n\t\t\t\t\t<line x1="5.0" y1="0.0" x2="560.0" y2="0.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n\t\t<group field="item" reverse="False"><!-- item group, only for sorting -->\n\t\t</group>\n    </groups>\n    <details>\n        <band height="17.0" canGrow="True" isVisible="True">\n\t\t\t<field left="10.0" top="2" width="110.0" height="15.0" textAlign="AlignLeft" suppressRepeated="True">department</field>\n\t\t\t<field left="130.0" top="2" width="270.0" height="15.0" textAlign="AlignLeft">item</field>\n\t\t\t<field left="400.0" top="2" width="150.0" height="15.0" textAlign="AlignRight" format="price">price</field>\n        </band>\n    </details>\n     <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Page:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.479+01	system	2026-12-07 21:05:05.479+01	system	0	20	D	price_list	it_IT	PRICE_LIST	Stampa listino	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa listino</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tpl.price_list_id,\n    pl.description,\n\td.description,\n\td.sorting,\n    pli.item_id,\n    it.description,\n    pli.price\nFROM price_list pl\nJOIN price_list_item pli ON pl.price_list_id = pli.price_list_id\nJOIN item it ON pli.item_id = it.item_id\nJOIN department d ON it.department_id = d.department_id\n        </select>\n\t\t<where>pl.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="id" description="Id" type="int">pl.price_list_id</condition>\n            <condition code="description" description="Descrizione" type="str">pl.description</condition>\n\t\t\t<condition code="department" description="Reparto" type="str">d.description</condition>\n\t\t\t<condition code="id_item" description="Id articolo" type="int">pli.item_id</condition>\n            <condition code="item" description="Articolo" type="str">it.description</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n        <fieldName>id</fieldName>\n        <fieldName>description</fieldName>\n\t\t<fieldName>department</fieldName>\n\t\t<fieldName>depsort</fieldName>\n\t\t<fieldName>id_item</fieldName>\n        <fieldName>item</fieldName>\n        <fieldName>price</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Azienda:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Data:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">STAMPA LISTINO</label>\n\t\t</band>\n\t\t<band height="20">\n\t\t\t<label left="0.0" top="0.0" width="60.0" height="20.0" fontWeight="Bold">Listino:</label>\n\t\t\t<field left="70.0" top="0.0" width="300.0" height="20.0">description</field>\n\t\t</band>\n\t\t<band height="20.0">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="120.0" y1="0.0" x2="120.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="480.0" y1="0.0" x2="480.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n           \t<label left="10.0" top="2.0" width="110.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Reparto</label>\n\t\t\t<label left="130.0" top="2.0" width="270.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Articolo</label>\n           \t<label left="400.0" top="2.0" width="150.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Prezzo</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="id" reverse="False"><!-- price list group -->\n\t\t\t<groupFooter>\n\t\t\t\t<band height="30.0" newPageAfter="True">\n\t\t\t\t\t<rectangle left="455.0" top="5.0" width="105.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<line x1="457.0" y1="26.0" x2="561.0" y2="26.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t\t\t<line x1="561.0" y1="7.0" x2="561.0" y2="27.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t\t\t<label left="460.0" top="10.0" width="80.0" height="15.0" fontWeight="Bold">Totale articoli:</label>\n\t\t\t\t\t<summary function="count" left="510.0" top="10.0" width="30.0" height="15.0" textAlign="AlignRight" fontWeight="Bold">item_id</summary>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n\t\t<group field="depsort" reverse="False"><!-- department group -->\n\t\t\t<groupFooter>\n\t\t\t\t<band height="10.0">\n\t\t\t\t\t<line x1="5.0" y1="0.0" x2="560.0" y2="0.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n\t\t<group field="item" reverse="False"><!-- item group, only for sorting -->\n\t\t</group>\n    </groups>\n    <details>\n        <band height="17.0" canGrow="True" isVisible="True">\n\t\t\t<field left="10.0" top="2" width="110.0" height="15.0" textAlign="AlignLeft" suppressRepeated="True">department</field>\n\t\t\t<field left="130.0" top="2" width="270.0" height="15.0" textAlign="AlignLeft">item</field>\n\t\t\t<field left="400.0" top="2" width="150.0" height="15.0" textAlign="AlignRight" format="price">price</field>\n        </band>\n    </details>\n     <pageFooter>\n        <band height="30.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Pagina:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.483+01	system	2026-12-07 21:05:05.483+01	system	0	21	D	order_A4ST_customer_copy	en_US	ORDER_CUSTOMER	Order report (A4 stripe) customer copy	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Order report customer copy</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\tev.image,\n\toh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name,\n\toh.total_amount,\n\toh.discount,\n\toh.total_amount - oh.discount AS to_be_paid,\n\toh.cash,\n\tit.customer_description || ' ' || coalesce(ol.variants, ''),\n\tol.quantity,\n\tol.price,\n\tol.amount\nFROM order_header oh\nJOIN order_line ol ON oh.order_header_id = ol.order_header_id\nJOIN event ev ON oh.event_id = ev.event_id\nJOIN item it ON ol.item_id = it.item_id;\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Order Id" type="int">oh.order_header_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n        <fieldName>event_description</fieldName>\n\t\t<fieldName>event_image</fieldName>\n\t\t<fieldName>order_id</fieldName>\n\t\t<fieldName>order_number</fieldName>\n        <fieldName>order_date</fieldName>\n        <fieldName>order_time</fieldName>\n        <fieldName>user</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n\t\t<fieldName>delivery</fieldName>\n        <fieldName>table_number</fieldName>\n        <fieldName>covers</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n\t\t<fieldName>total_amount</fieldName>\n        <fieldName>discount</fieldName>\n\t\t<fieldName>to_be_paid</fieldName>\n        <fieldName>cash</fieldName>\n        <fieldName>item</fieldName>\n        <fieldName>quantity</fieldName>\n        <fieldName>price</fieldName>\n\t\t<fieldName>amount</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<special left="140.0" top="0.0" width="260.0" height="22.0" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">companyDescription</special>\n\t\t\t<field left="140.0" top="27.0" width="260.0" height="18.0" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">event_description</field>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="order_id" reverse="False">\n\t\t\t<groupHeader>\n\t\t\t\t<band height="120.0" canGrow="True">\n\t\t\t\t\t<execute trigger="Before">\n# set order information\nband[1].value = 'Order ' + str(record['order_number']) + '  date ' + record['order_date'].toString('dd/MM/yyyy')\nband[2].value = 'Time ' + record['order_time'].toString('hh:mm:ss')\n\n# set table/covers/name base on delivery type\nif record['delivery'] == 'T':\n\ttext = 'Table: ' + str(record['table_number'] or '') + '  Covers: ' + str(record['covers'] or '')\n\tif record['customer_name']:\n\t\ttext += '  Name: ' + record['customer_name']\n\tband[5].value = text\nelse:\n\tband[5].value = 'EXPORT Name: ' + (record['customer_name'] or '')\n\t\t\t\t\t</execute>\n\t\t\t\t\t<field left="140.0" top="5.0" width="80.0" height="80.0">event_image</field>\n           \t\t\t<label left="230.0" top="10.0" width="180.0" height="24.0" color="darkBlue" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignLeft">replaced text</label> <!-- order number and date -->\n\t\t\t\t\t<label left="230.0" top="33.0" width="180.0" height="24.0" color="darkBlue" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignLeft">replaced text</label> <!-- order time -->\n\t\t\t\t\t<label left="230.0" top="60.0" width="60.0" height="15.0">Cash desk:</label>\n\t\t\t\t\t<field left="290.0" top="60.0" width="110.0" height="15.0" textAlign="AlignLeft">cash_desk</field>\n\t\t\t\t\t<label left="230.0" top="80.0" width="170.0" height="15.0">replaced text</label> <!-- order table and covers -->\n\t\t\t\t\t<!-- detail header -->\n            \t\t<label left="140.0" top="100.0" width="120.0" height="15.0" fontWeight="Bold">Item</label>\n           \t\t\t<label left="260.0" top="100.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Q.ty</label>\n            \t\t<label left="300.0" top="100.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Price</label>\n            \t\t<label left="350.0" top="100.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Amount</label>\n\t\t\t\t\t<line x1="140.0" y1="118.0" x2="400.0" y2="118.0" lineWidth="1.0"/>\n\t\t\t\t</band>\n\t\t\t</groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="80.0" newPageAfter="True" restartPageNumber="True">\n\t\t\t\t\t<execute trigger="Before">\n# print total or total/discount/amount due\nif record['discount'] == 0.0:\n\tband[3].isVisible = False\n\tband[4].isVisible = False\n\tband[5].isVisible = False\n\tband[6].isVisible = False\nelse:\n\tband[3].isVisible = True\n\tband[4].isVisible = True\n\tband[5].isVisible = True\n\tband[6].isVisible = True\n\t\t\t\t\t</execute>\n\t\t\t\t\t<line x1="140.0" y1="5.0" x2="400.0" y2="5.0" lineWidth="1.0"/>\n\t\t\t\t\t<label left="220.0" top="30.0" width="90.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight">Total amount:</label>\n\t\t\t\t\t<field left="310.0" top="30.0" width="70.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight" format="currency">total_amount</field>\n\t\t\t\t\t<label left="220.0" top="45.0" width="90.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight">Discount:</label>\n\t\t\t\t\t<field left="310.0" top="45.0" width="70.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight" format="currency">discount</field>\n\t\t\t\t\t<label left="220.0" top="60.0" width="90.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight">To be paid:</label>\n\t\t\t\t\t<field left="310.0" top="60.0" width="70.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight" format="currency">to_be_paid</field>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n    </groups>\n    <details>\n        <band height="17.0" canGrow="True" isVisible="True">\n\t\t\t<field left="140.0" top="2" width="120.0" height="15.0" canGrow="True" textAlign="AlignLeft">item</field>\n\t\t\t<field left="260.0" top="2" width="40.0" height="15.0" textAlign="AlignRight" format="quantity">quantity</field>\n            <field left="300.0" top="2" width="50.0" height="15.0" textAlign="AlignRight" format="price">price</field>\n\t\t\t<field left="350.0" top="2" width="50.0" height="15.0" textAlign="AlignRight" format="amount">amount</field>\n        </band>\n    </details>\n    <pageFooter>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.488+01	system	2026-12-07 21:05:05.488+01	system	0	22	D	order_A4ST_customer_copy	it_IT	ORDER_CUSTOMER	Stampa ordine (A4 fascia) copia cliente	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa ordine copia cliente</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\tev.image,\n\toh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name,\n\toh.total_amount,\n\toh.discount,\n\toh.total_amount - oh.discount AS to_be_paid,\n\toh.cash,\n\tit.customer_description || ' ' || coalesce(ol.variants, ''),\n\tol.quantity,\n\tol.price,\n\tol.amount\nFROM order_header oh\nJOIN order_line ol ON oh.order_header_id = ol.order_header_id\nJOIN event ev ON oh.event_id = ev.event_id\nJOIN item it ON ol.item_id = it.item_id;\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Order Id" type="int">oh.order_header_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n        <fieldName>event_description</fieldName>\n\t\t<fieldName>event_image</fieldName>\n\t\t<fieldName>order_id</fieldName>\n\t\t<fieldName>order_number</fieldName>\n        <fieldName>order_date</fieldName>\n        <fieldName>order_time</fieldName>\n        <fieldName>user</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n\t\t<fieldName>delivery</fieldName>\n        <fieldName>table_number</fieldName>\n        <fieldName>covers</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n\t\t<fieldName>total_amount</fieldName>\n        <fieldName>discount</fieldName>\n\t\t<fieldName>to_be_paid</fieldName>\n        <fieldName>cash</fieldName>\n        <fieldName>item</fieldName>\n        <fieldName>quantity</fieldName>\n        <fieldName>price</fieldName>\n\t\t<fieldName>amount</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<special left="140.0" top="0.0" width="260.0" height="22.0" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">companyDescription</special>\n\t\t\t<field left="140.0" top="27.0" width="260.0" height="18.0" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">event_description</field>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="order_id" reverse="False">\n\t\t\t<groupHeader>\n\t\t\t\t<band height="120.0" canGrow="True">\n\t\t\t\t\t<execute trigger="Before">\n# set order information\nband[1].value = 'Ordine ' + str(record['order_number']) + '  data ' + record['order_date'].toString('dd/MM/yyyy')\nband[2].value = 'Ora ' + record['order_time'].toString('hh:mm:ss')\n\n# set table/covers/name base on delivery type\nif record['delivery'] == 'T':\n\ttext = 'Tavolo: ' + str(record['table_number'] or '') + '  Coperti: ' + str(record['covers'] or '')\n\tif record['customer_name']:\n\t\ttext += '  Nome: ' + record['customer_name']\n\tband[5].value = text\nelse:\n\tband[5].value = 'ASPORTO Nome: ' + (record['customer_name'] or '')\n\t\t\t\t\t</execute>\n\t\t\t\t\t<field left="140.0" top="5.0" width="80.0" height="80.0">event_image</field>\n           \t\t\t<label left="230.0" top="10.0" width="180.0" height="24.0" color="darkBlue" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignLeft">replaced text</label> <!-- order number and date -->\n\t\t\t\t\t<label left="230.0" top="33.0" width="180.0" height="24.0" color="darkBlue" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignLeft">replaced text</label> <!-- order time -->\n\t\t\t\t\t<label left="230.0" top="60.0" width="60.0" height="15.0">Cassa:</label>\n\t\t\t\t\t<field left="290.0" top="60.0" width="110.0" height="15.0" textAlign="AlignLeft">cash_desk</field>\n\t\t\t\t\t<label left="230.0" top="80.0" width="170.0" height="15.0">replaced text</label> <!-- order table and covers -->\n\t\t\t\t\t<!-- detail header -->\n            \t\t<label left="140.0" top="100.0" width="120.0" height="15.0" fontWeight="Bold">Articolo</label>\n           \t\t\t<label left="260.0" top="100.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Q.tà</label>\n            \t\t<label left="300.0" top="100.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Prezzo</label>\n            \t\t<label left="350.0" top="100.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Importo</label>\n\t\t\t\t\t<line x1="140.0" y1="118.0" x2="400.0" y2="118.0" lineWidth="1.0"/>\n\t\t\t\t</band>\n\t\t\t</groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="80.0" newPageAfter="True" restartPageNumber="True">\n\t\t\t\t\t<execute trigger="Before">\n# print total or total/discount/amount due\nif record['discount'] == 0.0:\n\tband[3].isVisible = False\n\tband[4].isVisible = False\n\tband[5].isVisible = False\n\tband[6].isVisible = False\nelse:\n\tband[3].isVisible = True\n\tband[4].isVisible = True\n\tband[5].isVisible = True\n\tband[6].isVisible = True\n\t\t\t\t\t</execute>\n\t\t\t\t\t<line x1="140.0" y1="5.0" x2="400.0" y2="5.0" lineWidth="1.0"/>\n\t\t\t\t\t<label left="200.0" top="30.0" width="110.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight">Importo totale:</label>\n\t\t\t\t\t<field left="310.0" top="30.0" width="70.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight" format="currency">total_amount</field>\n\t\t\t\t\t<label left="220.0" top="45.0" width="90.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight">Sconto:</label>\n\t\t\t\t\t<field left="310.0" top="45.0" width="70.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight" format="currency">discount</field>\n\t\t\t\t\t<label left="220.0" top="60.0" width="90.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight">A pagare:</label>\n\t\t\t\t\t<field left="310.0" top="60.0" width="70.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight" format="currency">to_be_paid</field>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n    </groups>\n    <details>\n        <band height="17.0" canGrow="True" isVisible="True">\n\t\t\t<field left="140.0" top="2" width="120.0" height="15.0" canGrow="True" textAlign="AlignLeft">item</field>\n\t\t\t<field left="260.0" top="2" width="40.0" height="15.0" textAlign="AlignRight" format="quantity">quantity</field>\n            <field left="300.0" top="2" width="50.0" height="15.0" textAlign="AlignRight" format="currency">price</field>\n\t\t\t<field left="350.0" top="2" width="50.0" height="15.0" textAlign="AlignRight" format="currency">amount</field>\n        </band>\n    </details>\n    <pageFooter>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.49+01	system	2026-12-07 21:05:05.49+01	system	0	23	D	order_standard_A5_customer_copy	en_US	ORDER_CUSTOMER	Order report (A5) customer copy	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Order report customer copy</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A5</pageSize>\n        <topMargin type="float">5.0</topMargin>\n        <bottomMargin type="float">5.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\tev.image,\n\toh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name,\n\toh.total_amount,\n\toh.discount,\n\toh.total_amount - oh.discount AS amount_due,\n\toh.cash,\n\toh.change,\n\tdp.sorting,\n\tit.sorting,\n\tit.customer_description || ' ' || coalesce(ol.variants, ''),\n\tol.quantity,\n\tol.price,\n\tol.amount\nFROM company.order_header oh\nJOIN company.order_line ol ON oh.order_header_id = ol.order_header_id\nJOIN company.event ev ON oh.event_id = ev.event_id\nJOIN company.item it ON ol.item_id = it.item_id\nJOIN company.department dp ON it.department_id = dp.department_id\n\t\t</select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Order Id" type="int">oh.order_header_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n        <fieldName>event_description</fieldName>\n\t\t<fieldName>event_image</fieldName>\n\t\t<fieldName>order_id</fieldName>\n\t\t<fieldName>order_number</fieldName>\n        <fieldName>order_date</fieldName>\n        <fieldName>order_time</fieldName>\n        <fieldName>user</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n\t\t<fieldName>delivery</fieldName>\n        <fieldName>table_number</fieldName>\n        <fieldName>covers</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n\t\t<fieldName>total_amount</fieldName>\n        <fieldName>discount</fieldName>\n\t\t<fieldName>amount_due</fieldName>\n        <fieldName>cash</fieldName>\n\t\t<fieldName>change</fieldName>\n\t\t<fieldName>department_sorting</fieldName>\n\t\t<fieldName>item_sorting</fieldName>\n        <fieldName>item</fieldName>\n        <fieldName>quantity</fieldName>\n        <fieldName>price</fieldName>\n\t\t<fieldName>amount</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n\t<pageBackground>\n        <field left="140.0" top="0.0" width="100.0" height="100.0">event_image</field>\n    </pageBackground>\n    <pageHeader>\n        <band height="90.0">\n\t\t\t<special left="0.0" top="0.0" width="380.0" height="30.0" fontSize="10" textAlign="AlignHCenter">companyDescription</special>\n\t\t\t<!-- outline effect for event description -->\n\t\t\t<field left="1.0" top="31.0" width="380.0" height="60.0" fontName="Comic Sans MS" fontWeight="Bold" fontItalic="True" fontSize="18" textAlign="AlignHCenter" color="lightgray" >event_description</field>\n\t\t\t<field left="0.0" top="30.0" width="380.0" height="60.0" fontName="Comic Sans MS" fontWeight="Bold" fontItalic="True" fontSize="18" textAlign="AlignHCenter" >event_description</field>\n\t\t</band>\n\t\t<band height="25.0" canGrow="False">\n\t\t\t<execute trigger="Before">\n# set order information\nband[3].value = 'Order N. ' + str(record['order_number']) + '  Date ' + record['order_date'].toString('MM.dd.yyyy') + '  Time ' + record['order_time'].toString('hh:mm') + ' Cash desk: ' + record['cash_desk']\n\t\t\t</execute>\n\t\t\t<rectangle left="0.0" top="0.0" width="380.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="21.0" x2="380.0" y2="21.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="381.0" y1="2.0" x2="381.0" y2="22.0" lineWidth="2.0" style="SolidLine"/>\n   \t\t\t<label left="5.0" top="5.0" width="373.0" height="24.0" fontWeight="Bold" fontItalic="True" fontSize="9.0" textAlign="AlignLeft">replaced text</label>\n\t\t</band>\n\t\t<band height="20.0" canGrow="False">\n\t\t\t<execute trigger="Before">\nif record['delivery'] == 'T': # table\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<label left="5.0" top="5.0" width="60.0" height="15.0" fontWeight="Bold">Table number:</label>\n\t\t\t<field left="70.0" top="5.0" width="50.0" height="15.0">table_number</field>\n\t\t\t<field left="125.0" top="5.0" width="125.0" height="15.0">customer_name</field>\n\t\t\t<label left="310.0" top="5.0" width="50.0" height="15.0" fontWeight="Bold">Covers:</label>\n\t\t\t<field left="360.0" top="5.0" width="20.0" height="15.0">covers</field>\n\t\t</band>\n\t\t<band height="20.0" canGrow="False">\n\t\t\t<execute trigger="Before">\nif record['delivery'] == 'A': # takeaway\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<label left="5.0" top="5.0" width="50.0" height="15.0" fontWeight="Bold">TAKEAWAY</label>\n\t\t\t<label left="60.0" top="5.0" width="50.0" height="15.0" fontWeight="Bold">Name:</label>\n\t\t\t<field left="115.0" top="5.0" width="120.0" height="15.0">customer_name</field>\n\t\t</band>\n\t\t<band height="20.0" canGrow="False">\n\t\t\t<!-- detail header -->\n\t\t\t<rectangle left="0.0" top="0.0" width="383.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="200.0" y1="0.0" x2="200.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="255.0" y1="0.0" x2="255.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="315.0" y1="0.0" x2="315.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n       \t\t<label left="3.0" top="2.0" width="200.0" height="15.0" fontWeight="Bold">Item</label>\n   \t\t\t<label left="200.0" top="2.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Quantity</label>\n       \t\t<label left="260.0" top="2.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Price</label>\n       \t\t<label left="310.0" top="2.0" width="70.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Amount</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="order_id" reverse="False">\n\t\t\t<groupHeader>\t\t\t\t\n\t\t\t</groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="80.0" newPageAfter="True" restartPageNumber="True">\n\t\t\t\t\t<execute trigger="Before">\n# print total or total/discount/amount due\nif record['discount'] == 0.0:\n\tband[3].isVisible = False\n\tband[4].isVisible = False\n\tband[5].isVisible = False\n\tband[6].isVisible = False\nelse:\n\tband[3].isVisible = True\n\tband[4].isVisible = True\n\tband[5].isVisible = True\n\tband[6].isVisible = True\n\t\t\t\t\t</execute>\n\t\t\t\t\t<line x1="220.0" y1="10.0" x2="380.0" y2="10.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t\t\t<label left="220.0" top="15.0" width="90.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight">Total amount:</label>\n\t\t\t\t\t<field left="310.0" top="15.0" width="70.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight" format="currency">total_amount</field>\n\t\t\t\t\t<label left="220.0" top="30.0" width="90.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight">Discount:</label>\n\t\t\t\t\t<field left="310.0" top="30.0" width="70.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight" format="currency">discount</field>\n\t\t\t\t\t<label left="220.0" top="45.0" width="90.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight">Amount due:</label>\n\t\t\t\t\t<field left="310.0" top="45.0" width="70.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight" format="currency">amount_due</field>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n\t\t<group field="department_sorting" reverse="False">\n\t\t\t<groupFooter>\n\t\t\t\t<band height="8.0"> <!-- separator between departments -->\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n\t\t<group field="item_sorting" reverse="False">\n\t\t</group>\n    </groups>\n    <details>\n        <band height="17.0" canGrow="True" isVisible="True">\n\t\t\t<field left="3.0" top="2" width="200.0" height="15.0" canGrow="True" textAlign="AlignLeft">item</field>\n\t\t\t<field left="200.0" top="2" width="50.0" height="15.0" textAlign="AlignRight" format="quantity">quantity</field>\n            <field left="260.0" top="2" width="50.0" height="15.0" textAlign="AlignRight" format="price">price</field>\n\t\t\t<field left="310.0" top="2" width="70.0" height="15.0" textAlign="AlignRight" format="amount">amount</field>\n        </band>\n    </details>\n    <pageFooter>\n        <band height="25.0">\n            <!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="0.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontWeight="Bold" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="220.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="170.0" top="3.0" width="30.0" height="17.0" fontSize="8">Page:</label>\n\t\t\t<special left="200.0" top="3.0" width="35.0" height="17.0" fontSize="8" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="315.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="318.0" y1="18.0" x2="381.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="381.0" y1="3.0" x2="381.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="315.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="314.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="315.0" top="11.0" width="65.0" height="17.0" fontWeight="Bold" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.493+01	system	2026-12-07 21:05:05.493+01	system	0	24	D	order_standard_A5_customer_copy	it_IT	ORDER_CUSTOMER	Stampa ordine (A5) copia cliente	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa ordine copia cliente</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A5</pageSize>\n        <topMargin type="float">5.0</topMargin>\n        <bottomMargin type="float">5.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\tev.image,\n\toh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name,\n\toh.total_amount,\n\toh.discount,\n\toh.total_amount - oh.discount AS amount_due,\n\toh.cash,\n\toh.change,\n\tdp.sorting,\n\tit.sorting,\n\tit.customer_description || ' ' || coalesce(ol.variants, ''),\n\tol.quantity,\n\tol.price,\n\tol.amount\nFROM company.order_header oh\nJOIN company.order_line ol ON oh.order_header_id = ol.order_header_id\nJOIN company.event ev ON oh.event_id = ev.event_id\nJOIN company.item it ON ol.item_id = it.item_id\nJOIN company.department dp ON it.department_id = dp.department_id\n\t\t</select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Id ordine" type="int">oh.order_header_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n        <fieldName>event_description</fieldName>\n\t\t<fieldName>event_image</fieldName>\n\t\t<fieldName>order_id</fieldName>\n\t\t<fieldName>order_number</fieldName>\n        <fieldName>order_date</fieldName>\n        <fieldName>order_time</fieldName>\n        <fieldName>user</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n\t\t<fieldName>delivery</fieldName>\n        <fieldName>table_number</fieldName>\n        <fieldName>covers</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n\t\t<fieldName>total_amount</fieldName>\n        <fieldName>discount</fieldName>\n\t\t<fieldName>amount_due</fieldName>\n        <fieldName>cash</fieldName>\n\t\t<fieldName>change</fieldName>\n\t\t<fieldName>department_sorting</fieldName>\n\t\t<fieldName>item_sorting</fieldName>\n        <fieldName>item</fieldName>\n        <fieldName>quantity</fieldName>\n        <fieldName>price</fieldName>\n\t\t<fieldName>amount</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n\t<pageBackground>\n        <field left="140.0" top="0.0" width="100.0" height="100.0">event_image</field>\n    </pageBackground>\n    <pageHeader>\n        <band height="90.0">\n\t\t\t<special left="0.0" top="0.0" width="380.0" height="30.0" fontSize="10" textAlign="AlignHCenter">companyDescription</special>\n\t\t\t<!-- outline effect for event description -->\n\t\t\t<field left="1.0" top="31.0" width="380.0" height="60.0" fontName="Comic Sans MS" fontWeight="Bold" fontItalic="True" fontSize="18" textAlign="AlignHCenter" color="lightgray" >event_description</field>\n\t\t\t<field left="0.0" top="30.0" width="380.0" height="60.0" fontName="Comic Sans MS" fontWeight="Bold" fontItalic="True" fontSize="18" textAlign="AlignHCenter" >event_description</field>\n\t\t</band>\n\t\t<band height="25.0" canGrow="False">\n\t\t\t<execute trigger="Before">\n# set order information\nband[3].value = 'Ordine N. ' + str(record['order_number']) + '  del ' + record['order_date'].toString('dd/MM/yyyy') + '  ore ' + record['order_time'].toString('hh:mm') + ' Cassa: ' + record['cash_desk']\n\t\t\t</execute>\n\t\t\t<rectangle left="0.0" top="0.0" width="380.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="21.0" x2="380.0" y2="21.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="381.0" y1="2.0" x2="381.0" y2="22.0" lineWidth="2.0" style="SolidLine"/>\n   \t\t\t<label left="5.0" top="5.0" width="373.0" height="24.0" fontWeight="Bold" fontItalic="True" fontSize="9.0" textAlign="AlignLeft">replaced text</label>\n\t\t</band>\n\t\t<band height="20.0" canGrow="False">\n\t\t\t<execute trigger="Before">\nif record['delivery'] == 'T': # table\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<label left="5.0" top="5.0" width="60.0" height="15.0" fontWeight="Bold">Tavolo:</label>\n\t\t\t<field left="70.0" top="5.0" width="50.0" height="15.0">table_number</field>\n\t\t\t<field left="125.0" top="5.0" width="125.0" height="15.0">customer_name</field>\n\t\t\t<label left="310.0" top="5.0" width="50.0" height="15.0" fontWeight="Bold">Coperti:</label>\n\t\t\t<field left="360.0" top="5.0" width="20.0" height="15.0">covers</field>\n\t\t</band>\n\t\t<band height="20.0" canGrow="False">\n\t\t\t<execute trigger="Before">\nif record['delivery'] == 'A': # takeaway\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<label left="5.0" top="5.0" width="50.0" height="15.0" fontWeight="Bold">ASPORTO</label>\n\t\t\t<label left="60.0" top="5.0" width="50.0" height="15.0" fontWeight="Bold">Nome:</label>\n\t\t\t<field left="115.0" top="5.0" width="120.0" height="15.0">customer_name</field>\n\t\t</band>\n\t\t<band height="20.0" canGrow="False">\n\t\t\t<!-- detail header -->\n\t\t\t<rectangle left="0.0" top="0.0" width="383.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="200.0" y1="0.0" x2="200.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="255.0" y1="0.0" x2="255.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="315.0" y1="0.0" x2="315.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n       \t\t<label left="3.0" top="2.0" width="200.0" height="15.0" fontWeight="Bold">Articolo</label>\n   \t\t\t<label left="200.0" top="2.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Quantità</label>\n       \t\t<label left="260.0" top="2.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Prezzo</label>\n       \t\t<label left="310.0" top="2.0" width="70.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Importo</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="order_id" reverse="False">\n\t\t\t<groupHeader>\t\t\t\t\n\t\t\t</groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="80.0" newPageAfter="True" restartPageNumber="True">\n\t\t\t\t\t<execute trigger="Before">\n# print total or total/discount/amount due\nif record['discount'] == 0.0:\n\tband[3].isVisible = False\n\tband[4].isVisible = False\n\tband[5].isVisible = False\n\tband[6].isVisible = False\nelse:\n\tband[3].isVisible = True\n\tband[4].isVisible = True\n\tband[5].isVisible = True\n\tband[6].isVisible = True\n\t\t\t\t\t</execute>\n\t\t\t\t\t<line x1="220.0" y1="10.0" x2="380.0" y2="10.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t\t\t<label left="220.0" top="15.0" width="90.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight">Totale:</label>\n\t\t\t\t\t<field left="310.0" top="15.0" width="70.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight" format="currency">total_amount</field>\n\t\t\t\t\t<label left="220.0" top="30.0" width="90.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight">Sconto:</label>\n\t\t\t\t\t<field left="310.0" top="30.0" width="70.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight" format="currency">discount</field>\n\t\t\t\t\t<label left="220.0" top="45.0" width="90.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight">Importo:</label>\n\t\t\t\t\t<field left="310.0" top="45.0" width="70.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignRight" format="currency">amount_due</field>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n\t\t<group field="department_sorting" reverse="False">\n\t\t\t<groupFooter>\n\t\t\t\t<band height="8.0"> <!-- separator between departments -->\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n\t\t<group field="item_sorting" reverse="False">\n\t\t</group>\n    </groups>\n    <details>\n        <band height="17.0" canGrow="True" isVisible="True">\n\t\t\t<field left="0.0" top="2" width="200.0" height="15.0" canGrow="True" textAlign="AlignLeft">item</field>\n\t\t\t<field left="200.0" top="2" width="50.0" height="15.0" textAlign="AlignRight" format="quantity">quantity</field>\n            <field left="260.0" top="2" width="50.0" height="15.0" textAlign="AlignRight" format="price">price</field>\n\t\t\t<field left="310.0" top="2" width="70.0" height="15.0" textAlign="AlignRight" format="amount">amount</field>\n        </band>\n    </details>\n    <pageFooter>\n        <band height="25.0">\n            <!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="0.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontWeight="Bold" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="220.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="160.0" top="3.0" width="40.0" height="17.0" fontSize="8">Pagina:</label>\n\t\t\t<special left="200.0" top="3.0" width="35.0" height="17.0" fontSize="8" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="315.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="318.0" y1="18.0" x2="381.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="381.0" y1="3.0" x2="381.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="315.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="314.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="315.0" top="11.0" width="65.0" height="17.0" fontWeight="Bold" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.496+01	system	2026-12-07 21:05:05.496+01	system	0	25	D	order_TM20_customer_copy	en_US	ORDER_CUSTOMER	Order report (TM20) customer copy	<report version="1.0" printMethod="DRIVER">\n    <options>\n\t\t<documentName type="str">Order report customer copy</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">Custom</pageSize>\n\t\t<pageWidth type="int">227</pageWidth> <!-- size must be set in printer driver -->\n\t\t<pageHeight type="int">842</pageHeight> <!-- size must be set in printer driver -->\n\t\t<pageLayoutMode type="str">Standard</pageLayoutMode>\n\t\t<ignoreWarningOnSetPageLayout type="bool">True</ignoreWarningOnSetPageLayout>\n        <topMargin type="float">0.0</topMargin>\n        <bottomMargin type="float">0.0</bottomMargin>\n        <leftMargin type="float">0.0</leftMargin>\n        <rightMargin type="float">0.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n\t</options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\tev.image,\n\toh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name,\n\toh.total_amount,\n\toh.discount,\n\toh.total_amount - oh.discount AS amount_due,\n\toh.cash,\n\toh.change,\n\tit.customer_description || ' ' || coalesce(ol.variants, ''),\n\tol.quantity,\n\tol.price,\n\tol.amount\nFROM order_header oh\nJOIN order_line ol ON oh.order_header_id = ol.order_header_id\nJOIN event ev ON oh.event_id = ev.event_id\nJOIN item it ON ol.item_id = it.item_id;\n\t\t</select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Order Id" type="int">oh.order_header_id</condition>\n        </conditions>\n\t\t<orderBy>it.sorting</orderBy>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n        <fieldName>event_description</fieldName>\n\t\t<fieldName>event_image</fieldName>\n\t\t<fieldName>order_id</fieldName>\n\t\t<fieldName>order_number</fieldName>\n        <fieldName>order_date</fieldName>\n        <fieldName>order_time</fieldName>\n        <fieldName>user</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n\t\t<fieldName>delivery</fieldName>\n        <fieldName>table_number</fieldName>\n        <fieldName>covers</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n\t\t<fieldName>total_amount</fieldName>\n        <fieldName>discount</fieldName>\n\t\t<fieldName>amount_due</fieldName>\n        <fieldName>cash</fieldName>\n\t\t<fieldName>change</fieldName>\n        <fieldName>item</fieldName>\n        <fieldName>quantity</fieldName>\n        <fieldName>price</fieldName>\n\t\t<fieldName>amount</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n        <band height="100.0">\n\t\t\t<special left="0.0" top="0.0" width="227.0" height="18.0" fontSize="10" fontItalic="True" textAlign="AlignHCenter">companyDescription</special>\n\t\t\t<field left="70.0" top="20.0" width="70.0" height="60.0">event_image</field>\n\t\t\t<field left="0.0" top="80.0" width="227.0" height="18.0" fontSize="10" fontWeight="Bold" fontItalic="True" textAlign="AlignHCenter">event_description</field>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="order_id" reverse="False">\n\t\t\t<groupHeader>\n\t\t\t\t<band height="80.0">\n\t\t\t\t\t<execute trigger="Before">\n# set order information\nband[0].value = f"Order {record['order_number'] or ''} Date {record['order_date'].toString('MM.dd.yyyy')} Time {record['order_time'].toString('hh:mm')}"\n\n# set table/covers base on delivery type\nif record['delivery'] == 'T':\n\tband[1].value = f"Table: {str(record['table_number'] or '')} Seats: {str(record['covers'] or '')}"\nelse:\n\tband[1].value = 'TAKE-AWAY'\n# set name\nband[2].value = f"Name: {record['customer_name'] or ''}"\n# set cash desk and user\nband[3].value = f"Cash desk: {record['cash_desk'] or ''}/{record['user'] or ''}"\n\t\t\t\t\t</execute>\n           \t\t\t<label left="0.0" top="0.0" width="227.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">replaced text</label><!-- order number date -->\n\t\t\t\t\t<label left="0.0" top="15.0" width="227.0" height="15.0" textAlign="AlignLeft">replaced text</label><!-- table -->\n\t\t\t\t\t<label left="0.0" top="30.0" width="227.0" height="15.0" textAlign="AlignLeft">replaced text</label><!-- name -->\n\t\t\t\t\t<label left="0.0" top="45.0" width="227.0" height="15.0" textAlign="AlignLeft">replaced text</label><!-- cash desk and user -->\n\t\t\t\t\t<!-- detail header -->\n            \t\t<label left="0.0" top="62.0" width="105.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Item</label>\n           \t\t<label left="105.0" top="62.0" width="25.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Q.ty</label>\n            \t\t<label left="130.0" top="62.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Price</label>\n            \t\t<label left="180.0" top="62.0" width="47.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Amount</label>\n\t\t\t\t\t<line x1="0.0" y1="80.0" x2="227.0" y2="80.0" lineWidth="1.0"/>\n\t\t\t\t</band>\n\t\t\t</groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="3" isVisible="True">\n\t\t\t\t\t<line x1="0.0" y1="3.0" x2="227.0" y2="3.0" lineWidth="1.0"/>\n\t\t\t\t</band>\n\t\t\t\t<band height="25.0" canGrow="True">\n\t\t\t\t\t<label left="0.0" top="10.0" width="160.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Total amount:</label>\n\t\t\t\t\t<field left="160.0" top="10.0" width="65.0" height="15.0" fontWeight="Bold" textAlign="AlignRight" format="currency">total_amount</field>\n\t\t\t\t</band>\n\t\t\t\t<band height="30.0" canGrow="True">\n\t\t\t\t\t<execute trigger="Before">\n# hide if no discount\nif record['discount'] == 0.0:\n\tband.isVisible = False\n\t\t\t\t\t</execute>\n\t\t\t\t\t<label left="0.0" top="0.0" width="160.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Discount:</label>\n\t\t\t\t\t<field left="160.0" top="0.0" width="65.0" height="15.0" fontWeight="Bold" textAlign="AlignRight" format="currency">discount</field>\n\t\t\t\t\t<label left="0.0" top="15.0" width="160.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Amount due:</label>\n\t\t\t\t\t<field left="160.0" top="15.0" width="65.0" height="15.0" fontWeight="Bold" textAlign="AlignRight" format="currency">amount_due</field>\n\t\t\t\t</band>\n\t\t\t\t<band height="30.0" canGrow="True">\n\t\t\t\t\t<execute trigger="Before">\n# hide if no change\nif record['change'] == 0.0:\n\tband.isVisible = False\n\t\t\t\t\t</execute>\n\t\t\t\t\t<label left="0.0" top="0.0" width="160.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Cash:</label>\n\t\t\t\t\t<field left="160.0" top="0.0" width="65.0" height="15.0" fontWeight="Bold" textAlign="AlignRight" format="currency">cash</field>\n\t\t\t\t\t<label left="0.0" top="15.0" width="160.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Change:</label>\n\t\t\t\t\t<field left="160.0" top="15.0" width="65.0" height="15.0" fontWeight="Bold" textAlign="AlignRight" format="currency">change</field>\n\t\t\t\t</band>\n\t\t\t\t<band height="35.0">\n\t\t\t\t\t<!-- Application Name and reference -->\n\t\t\t\t\t<label left="0.0" top="20.0" width="227.0" height="15.0" fontItalic="True" fontSize="8" textAlign="AlignLeft">pySagra - info@paolodestefani.it</label>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n    </groups>\n    <details>\n        <band height="15.0" canGrow="True" isVisible="True">\n\t\t\t<field left="0.0" top="1" width="105.0" height="15.0" canGrow="True" textAlign="AlignLeft">item</field>\n\t\t\t<field left="105.0" top="1" width="25.0" height="15.0" textAlign="AlignRight" format="quantity">quantity</field>\n            <field left="130.0" top="1" width="50.0" height="15.0" textAlign="AlignRight" format="price">price</field>\n\t\t\t<field left="180.0" top="1" width="47.0" height="15.0" textAlign="AlignRight" format="amount">amount</field>\n        </band>\n    </details>\n    <pageFooter>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.499+01	system	2026-12-07 21:05:05.499+01	system	0	26	D	order_TM20_customer_copy	it_IT	ORDER_CUSTOMER	Stampa ordine (TM20) copia cliente	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa ordine copia cliente</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">Custom</pageSize>\n\t\t<pageWidth type="int">227</pageWidth> <!-- size must be set in printer driver -->\n\t\t<pageHeight type="int">842</pageHeight> <!-- size must be set in printer driver -->\n\t\t<pageLayoutMode type="str">Standard</pageLayoutMode>\n\t\t<ignoreWarningOnSetPageLayout type="bool">True</ignoreWarningOnSetPageLayout>\n        <topMargin type="float">0.0</topMargin>\n        <bottomMargin type="float">0.0</bottomMargin>\n        <leftMargin type="float">0.0</leftMargin>\n        <rightMargin type="float">0.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n\t\t<MacOSFontScaleFactor type="float">120.0</MacOSFontScaleFactor>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\tev.image,\n\toh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name,\n\toh.total_amount,\n\toh.discount,\n\toh.total_amount - oh.discount AS amount_due,\n\toh.cash,\n\toh.change,\n\tit.customer_description || ' ' || coalesce(ol.variants, ''),\n\tol.quantity,\n\tol.price,\n\tol.amount\nFROM order_header oh\nJOIN order_line ol ON oh.order_header_id = ol.order_header_id\nJOIN event ev ON oh.event_id = ev.event_id\nJOIN item it ON ol.item_id = it.item_id;\n\t\t</select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Order Id" type="int">oh.order_header_id</condition>\n        </conditions>\n\t\t<orderBy>it.sorting</orderBy>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n        <fieldName>event_description</fieldName>\n\t\t<fieldName>event_image</fieldName>\n\t\t<fieldName>order_id</fieldName>\n\t\t<fieldName>order_number</fieldName>\n        <fieldName>order_date</fieldName>\n        <fieldName>order_time</fieldName>\n        <fieldName>user</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n\t\t<fieldName>delivery</fieldName>\n        <fieldName>table_number</fieldName>\n        <fieldName>covers</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n\t\t<fieldName>total_amount</fieldName>\n        <fieldName>discount</fieldName>\n\t\t<fieldName>amount_due</fieldName>\n        <fieldName>cash</fieldName>\n\t\t<fieldName>change</fieldName>\n        <fieldName>item</fieldName>\n        <fieldName>quantity</fieldName>\n        <fieldName>price</fieldName>\n\t\t<fieldName>amount</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n        <band height="100.0">\n\t\t\t<special left="0.0" top="0.0" width="227.0" height="18.0" fontSize="10" fontItalic="True" textAlign="AlignHCenter">companyDescription</special>\n\t\t\t<field left="70.0" top="20.0" width="70.0" height="60.0">event_image</field>\n\t\t\t<field left="0.0" top="80.0" width="227.0" height="18.0" fontSize="10" fontWeight="Bold" fontItalic="True" textAlign="AlignHCenter">event_description</field>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="order_id" reverse="False">\n\t\t\t<groupHeader>\n\t\t\t\t<band height="80.0">\n\t\t\t\t\t<execute trigger="Before">\n# set order information\nband[0].value = f"Ordine {record['order_number'] or ''} Data {record['order_date'].toString('dd/MM/yyyy')} Ore {record['order_time'].toString('hh:mm')}"\n\n# set table/covers base on delivery type\nif record['delivery'] == 'T':\n\tband[1].value = f"Tavolo: {str(record['table_number'] or '')} Coperti: {str(record['covers'] or '')}"\nelse:\n\tband[1].value = 'TAKE-AWAY'\n# set name\nband[2].value = f"Nome: {record['customer_name'] or ''}"\n# set cash desk and user\nband[3].value = f"Cassa: {record['cash_desk'] or ''}/{record['user'] or ''}"\n\t\t\t\t\t</execute>\n           \t\t\t<label left="0.0" top="0.0" width="227.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">replaced text</label><!-- order number date -->\n\t\t\t\t\t<label left="0.0" top="15.0" width="227.0" height="15.0" textAlign="AlignLeft">replaced text</label><!-- table -->\n\t\t\t\t\t<label left="0.0" top="30.0" width="227.0" height="15.0" textAlign="AlignLeft">replaced text</label><!-- name -->\n\t\t\t\t\t<label left="0.0" top="45.0" width="227.0" height="15.0" textAlign="AlignLeft">replaced text</label><!-- cash desk and user -->\n\t\t\t\t\t<!-- detail header -->\n            \t\t<label left="0.0" top="62.0" width="105.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">Articolo</label>\n           \t\t\t<label left="105.0" top="62.0" width="25.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Q.tà</label>\n            \t\t<label left="130.0" top="62.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Prezzo</label>\n            \t\t<label left="180.0" top="62.0" width="47.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Importo</label>\n\t\t\t\t\t<line x1="0.0" y1="80.0" x2="227.0" y2="80.0" lineWidth="1.0"/>\n\t\t\t\t</band>\n\t\t\t</groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="3" isVisible="True">\n\t\t\t\t\t<line x1="0.0" y1="3.0" x2="227.0" y2="3.0" lineWidth="1.0"/>\n\t\t\t\t</band>\n\t\t\t\t<band height="25.0" canGrow="True">\n\t\t\t\t\t<label left="0.0" top="10.0" width="160.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Importo totale:</label>\n\t\t\t\t\t<field left="160.0" top="10.0" width="65.0" height="15.0" fontWeight="Bold" textAlign="AlignRight" format="currency">total_amount</field>\n\t\t\t\t</band>\n\t\t\t\t<band height="30.0" canGrow="True">\n\t\t\t\t\t<execute trigger="Before">\n# hide if no discount\nif record['discount'] == 0.0:\n\tband.isVisible = False\n\t\t\t\t\t</execute>\n\t\t\t\t\t<label left="0.0" top="0.0" width="160.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Sconto:</label>\n\t\t\t\t\t<field left="160.0" top="0.0" width="65.0" height="15.0" fontWeight="Bold" textAlign="AlignRight" format="currency">discount</field>\n\t\t\t\t\t<label left="0.0" top="15.0" width="160.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">A pagare:</label>\n\t\t\t\t\t<field left="160.0" top="15.0" width="65.0" height="15.0" fontWeight="Bold" textAlign="AlignRight" format="currency">amount_due</field>\n\t\t\t\t</band>\n\t\t\t\t<band height="30.0" canGrow="True">\n\t\t\t\t\t<execute trigger="Before">\n# hide if no change\nif record['change'] == 0.0:\n\tband.isVisible = False\n\t\t\t\t\t</execute>\n\t\t\t\t\t<label left="0.0" top="0.0" width="160.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Contante:</label>\n\t\t\t\t\t<field left="160.0" top="0.0" width="65.0" height="15.0" fontWeight="Bold" textAlign="AlignRight" format="currency">cash</field>\n\t\t\t\t\t<label left="0.0" top="15.0" width="160.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Resto:</label>\n\t\t\t\t\t<field left="160.0" top="15.0" width="65.0" height="15.0" fontWeight="Bold" textAlign="AlignRight" format="currency">change</field>\n\t\t\t\t</band>\n\t\t\t\t<band height="35.0">\n\t\t\t\t\t<!-- Application Name and reference -->\n\t\t\t\t\t<label left="0.0" top="20.0" width="227.0" height="15.0" fontItalic="True" fontSize="8" textAlign="AlignLeft">pySagra - info@paolodestefani.it</label>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n    </groups>\n    <details>\n        <band height="15.0" canGrow="True" isVisible="True">\n\t\t\t<field left="0.0" top="1" width="105.0" height="15.0" canGrow="True" textAlign="AlignLeft">item</field>\n\t\t\t<field left="105.0" top="1" width="25.0" height="15.0" textAlign="AlignRight" format="quantity">quantity</field>\n            <field left="130.0" top="1" width="50.0" height="15.0" textAlign="AlignRight" format="price">price</field>\n\t\t\t<field left="180.0" top="1" width="47.0" height="15.0" textAlign="AlignRight" format="amount">amount</field>\n        </band>\n    </details>\n    <pageFooter>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.501+01	system	2026-12-07 21:05:05.501+01	system	0	27	D	order_A4ST_department_copy	en_US	ORDER_DEPARTMENT	Order report (A4 stripe) department copy	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Order report customer copy</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\tohd.order_header_department_id AS order_header_department_id,\n    oh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\tohd.department_id,\n\tdep.description,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name,\n\tohd.barcode,\n\tohd.note,\n    ohd.other_departments,\n\tit.description || ' ' || coalesce(olid.variants, ''),\n\tolid.quantity\nFROM order_header_department ohd\nJOIN order_header oh ON ohd.order_header_id = oh.order_header_id\nJOIN event ev ON oh.event_id = ev.event_id\nJOIN order_line_department olid ON ohd.order_header_department_id = olid.order_header_department_id\nJOIN department dep ON ohd.department_id = dep.department_id\nJOIN item it ON olid.item_id = it.item_id\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Order Id" type="int">oh.order_header_id</condition>\n\t\t\t<condition code="department_id" description="Department Id" type="int">ohd.department_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>order_header_department_id</fieldName>\n\t\t<fieldName>order_header_id</fieldName>\n        <fieldName>order_number</fieldName>\n        <fieldName>order_date</fieldName>\n        <fieldName>order_time</fieldName>\n        <fieldName>user</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n        <fieldName>delivery</fieldName>\n\t\t<fieldName>department_id</fieldName>\n\t\t<fieldName>department_description</fieldName>\n\t\t<fieldName>table_number</fieldName>\n        <fieldName>covers</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n\t\t<fieldName>barcode</fieldName>\n        <fieldName>department_note</fieldName>\n\t\t<fieldName>other_departments</fieldName>\n\t\t<fieldName>item</fieldName>\n        <fieldName>quantity</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<special left="140.0" top="0.0" width="260.0" height="22.0" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">companyDescription</special>\n\t\t\t<field left="140.0" top="27.0" width="260.0" height="18.0" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">event_description</field>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="order_header_id">\n\t\t</group>\n\t\t<group field="order_header_department_id">\n\t\t\t<groupHeader>\n\t\t\t\t<band height="120.0" canGrow="True">\n\t\t\t\t\t<execute trigger="Before">\n# set order information\nband[2].value = 'Order ' + str(record['order_number']) + '  date ' + record['order_date'].toString('dd/MM/yyyy') + ' Time ' + record['order_time'].toString('hh:mm')\n\n# set table/covers/name base on delivery type\nif record['delivery'] == 'T':\n\ttext = 'Table: ' + str(record['table_number'] or '') + '  Covers: ' + str(record['covers'] or '')\n\tif record['customer_name']:\n\t\ttext += '  Name: ' + record['customer_name']\nelse:\n\ttext = 'EXPORT Name: ' + (record['customer_name'] or '')\n\nband[3].value = text\n\nband[4].value = 'Cash desk: ' + record['cash_desk'] + ' Operator: ' + record['user']\n\t\t\t\t\t</execute>\n\t\t\t\t\t<rectangle xRadius="4.0" yRadius="4.0" left="170.0" top="0.0" width="200.0" height="30.0" lineWidth="0.5"/>\n\t\t\t\t\t<field left="140" top="0" width="260" height="30" fontWeight="Bold" fontSize="16" textAlign="AlignHCenter">department_description</field>\n           \t\t\t<label left="140.0" top="40.0" width="260.0" height="24.0" color="darkBlue" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignLeft">replaced text</label> <!-- order number and date -->\n\t\t\t\t\t<label left="140.0" top="60.0" width="260.0" height="15.0" fontSize="10">replaced text</label> <!-- order table and covers -->\n\t\t\t\t\t<label left="140.0" top="80.0" width="260.0" height="15.0" fontSize="7">replaced text</label> <!-- cash desk and operator -->\n\t\t\t\t\t<!-- detail header -->\n            \t\t<label left="140.0" top="100.0" width="200.0" height="15.0" fontWeight="Bold" canGrow="True">Item</label>\n           \t\t\t<label left="350.0" top="100.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Quantity</label>\n\t\t\t\t\t<line x1="140.0" y1="118.0" x2="400.0" y2="118.0" lineWidth="1.0"/>\n\t\t\t\t</band>\n\t\t\t</groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band  newPageAfter="True">\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n    </groups>\n    <details>\n        <band height="17.0" canGrow="True" isVisible="True">\n\t\t\t<field left="140.0" top="2" width="200.0" height="15.0" canGrow="True" textAlign="AlignLeft">item</field>\n\t\t\t<field left="350.0" top="2" width="50.0" height="15.0" textAlign="AlignRight" format="quantity">quantity</field>\n        </band>\n    </details>\n    <pageFooter>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.503+01	system	2026-12-07 21:05:05.503+01	system	0	28	D	order_A4ST_department_copy	it_IT	ORDER_DEPARTMENT	Stampa ordine (A4 fascia) copia reparto	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa rdine A4STcopia reparto</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\tohd.order_header_department_id,\n    oh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\tohd.department_id,\n\tdep.description,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name,\n\tohd.barcode,\n\tohd.note,\n    ohd.other_departments,\n\tit.description || ' ' || coalesce(olid.variants, ''),\n\tolid.quantity\nFROM order_header_department ohd\nJOIN order_header oh ON ohd.order_header_id = oh.order_header_id\nJOIN event ev ON oh.event_id = ev.event_id\nJOIN order_line_department olid ON ohd.order_header_department_id = olid.order_header_department_id\nJOIN department dep ON ohd.department_id = dep.department_id\nJOIN item it ON olid.item_id = it.item_id\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Id Ordine" type="int">oh.order_header_id</condition>\n\t\t\t<condition code="department_id" description="Id Reparto" type="int">ohd.department_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>order_header_department_id</fieldName>\n\t\t<fieldName>order_header_id</fieldName>\n        <fieldName>order_number</fieldName>\n        <fieldName>order_date</fieldName>\n        <fieldName>order_time</fieldName>\n        <fieldName>user</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n        <fieldName>delivery</fieldName>\n\t\t<fieldName>department_id</fieldName>\n\t\t<fieldName>department_description</fieldName>\n\t\t<fieldName>table_number</fieldName>\n        <fieldName>covers</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n\t\t<fieldName>barcode</fieldName>\n        <fieldName>department_note</fieldName>\n\t\t<fieldName>other_departments</fieldName>\n\t\t<fieldName>item</fieldName>\n        <fieldName>quantity</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<special left="140.0" top="0.0" width="260.0" height="22.0" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">companyDescription</special>\n\t\t\t<field left="140.0" top="27.0" width="260.0" height="18.0" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">event_description</field>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="order_header_id">\n\t\t</group>\n\t\t<group field="order_header_department_id">\n\t\t\t<groupHeader>\n\t\t\t\t<band height="120.0" canGrow="True">\n\t\t\t\t\t<execute trigger="Before">\n# set order information\nband[2].value = 'Ordine ' + str(record['order_number']) + '  data ' + record['order_date'].toString('dd/MM/yyyy') + ' Ora ' + record['order_time'].toString('hh:mm')\n\n# set table/covers/name base on delivery type\nif record['delivery'] == 'T':\n\ttext = 'Tavolo: ' + str(record['table_number'] or '') + '  Coperti: ' + str(record['covers'] or '')\n\tif record['customer_name']:\n\t\ttext += '  Nome: ' + record['customer_name']\nelse:\n\ttext = 'ASPORTO Nome: ' + (record['customer_name'] or '')\n\nband[3].value = text\n\nband[4].value = 'Cassa: ' + record['cash_desk'] + ' Operatore: ' + record['user']\n\t\t\t\t\t</execute>\n\t\t\t\t\t<rectangle xRadius="4.0" yRadius="4.0" left="170.0" top="0.0" width="200.0" height="30.0" lineWidth="0.5"/>\n\t\t\t\t\t<field left="140" top="0" width="260" height="30" fontWeight="Bold" fontSize="16" textAlign="AlignHCenter">department_description</field>\n           \t\t\t<label left="140.0" top="40.0" width="260.0" height="24.0" color="darkBlue" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignLeft">replaced text</label> <!-- order number and date -->\n\t\t\t\t\t<label left="140.0" top="60.0" width="260.0" height="15.0" fontSize="10">replaced text</label> <!-- order table and covers -->\n\t\t\t\t\t<label left="140.0" top="80.0" width="260.0" height="15.0" fontSize="7">replaced text</label> <!-- cash desk and operator -->\n\t\t\t\t\t<!-- detail header -->\n            \t\t<label left="140.0" top="100.0" width="200.0" height="15.0" fontWeight="Bold" canGrow="True">Articolo</label>\n           \t\t\t<label left="350.0" top="100.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Quantità</label>\n\t\t\t\t\t<line x1="140.0" y1="118.0" x2="400.0" y2="118.0" lineWidth="1.0"/>\n\t\t\t\t</band>\n\t\t\t</groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band  newPageAfter="True">\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n    </groups>\n    <details>\n        <band height="17.0" canGrow="True" isVisible="True">\n\t\t\t<field left="140.0" top="2" width="200.0" height="15.0" canGrow="True" textAlign="AlignLeft">item</field>\n\t\t\t<field left="350.0" top="2" width="50.0" height="15.0" textAlign="AlignRight" format="quantity">quantity</field>\n        </band>\n    </details>\n    <pageFooter>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.505+01	system	2026-12-07 21:05:05.505+01	system	0	29	D	order_standard_A5_department_copy	en_US	ORDER_DEPARTMENT	Order report (A5) department copy	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Order report department copy</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A5</pageSize>\n        <topMargin type="float">5.0</topMargin>\n        <bottomMargin type="float">5.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\tohd.order_header_department_id AS order_header_department_id,\n    oh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\tohd.department_id,\n\tdep.description,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name,\n\tohd.barcode,\n\tohd.note,\n    ohd.other_departments,\n\tit.description || ' ' || coalesce(olid.variants, ''),\n\tolid.quantity\nFROM order_header_department ohd\nJOIN order_header oh ON ohd.order_header_id = oh.order_header_id\nJOIN event ev ON oh.event_id = ev.event_id\nJOIN order_line_department olid ON ohd.order_header_department_id = olid.order_header_department_id\nJOIN department dep ON ohd.department_id = dep.department_id\nJOIN item it ON olid.item_id = it.item_id\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Order Id" type="int">oh.order_header_id</condition>\n\t\t\t<condition code="department_id" description="Department Id" type="int">ohd.department_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>order_header_department_id</fieldName>\n\t\t<fieldName>order_header_id</fieldName>\n        <fieldName>order_number</fieldName>\n        <fieldName>order_date</fieldName>\n        <fieldName>order_time</fieldName>\n        <fieldName>user</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n        <fieldName>delivery</fieldName>\n\t\t<fieldName>department_id</fieldName>\n\t\t<fieldName>department_description</fieldName>\n\t\t<fieldName>table_number</fieldName>\n        <fieldName>covers</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n\t\t<fieldName>barcode</fieldName>\n        <fieldName>department_note</fieldName>\n\t\t<fieldName>other_departments</fieldName>\n\t\t<fieldName>item</fieldName>\n        <fieldName>quantity</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n        <band height="20.0">\n\t\t\t<field left="0.0" top="0.0" width="190.0" height="15.0" fontWeight="Bold" fontSize="6" fontItalic="True" textAlign="AlignLeft">event_description</field>\n\t\t\t<special left="190.0" top="0.0" width="190.0" height="15.0" fontWeight="Bold" fontSize="6" fontItalic="True" textAlign="AlignRight">companyDescription</special>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="order_header_id" reverse="False">\n\t\t</group>\n\t\t<group field="order_header_department_id" reverse="False">\n\t\t\t<groupHeader>\n\t\t\t\t<band height="140.0" canGrow="True">\n\t\t\t\t\t<execute trigger="Before">\nif record['delivery'] == 'A':\n\tband[6].isVisible = True\n\tband[7].isVisible = False\n\tband[8].isVisible = False\n\tband[9].isVisible = False\n\tband[10].isVisible = False\nelse:\n\tband[6].isVisible = False\n\tband[7].isVisible = True\n\tband[8].isVisible = True\n\tband[9].isVisible = True\n\tband[10].isVisible = True\n\n# no other department\nif record['other_departments'] is None:\n\trecord['other_departments'] = 'None'\n\t\t\t\t\t</execute>\n           \t\t\t<label left="0.0" top="0.0" width="40.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignLeft">Order</label>\n\t\t\t\t\t<field left="0.0" top="12.0" width="50.0" height="20.0" fontWeight="Bold" fontSize="14" textAlign="AlignLeft">order_number</field>\n\t\t\t\t\t<label left="60.0" top="0.0" width="40.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignLeft">Date</label>\n\t\t\t\t\t<field left="60.0" top="12.0" width="80.0" height="20.0" fontWeight="Bold" fontSize="14" textAlign="AlignLeft">order_date</field>\n\t\t\t\t\t<label left="150.0" top="0.0" width="30.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignLeft">Time</label>\n\t\t\t\t\t<field left="150.0" top="12.0" width="90.0" height="20.0" fontWeight="Bold" fontSize="14" textAlign="AlignLeft" format="hh:mm">order_time</field>\n\t\t\t\t\t<label left="50.0" top="37.0" width="200.0" height="30.0" fontWeight="Bold" fontSize="16">TAKE AWAY</label>\n\t\t\t\t\t<label left="0.0" top="50.0" width="45.0" height="15.0" textAlign="AlignRight">Table:</label>\n\t\t\t\t\t<field left="50.0" top="50.0" width="70.0" height="20.0" fontWeight="Bold" fontSize="16" textAlign="AlignLeft">table_number</field>\n\t\t\t\t\t<label left="145.0" top="50.0" width="45.0" height="15.0" textAlign="AlignRight">Covers:</label>\n\t\t\t\t\t<field left="195.0" top="50.0" width="70.0" height="20.0" fontWeight="Bold" fontSize="16" textAlign="AlignLeft">covers</field>\n\t\t\t\t\t<label left="0.0" top="70.0" width="45.0" height="15.0" textAlign="AlignRight">Name:</label>\n\t\t\t\t\t<field left="50.0" top="70.0" width="170.0" height="20.0" fontSize="12" textAlign="AlignLeft">customer_name</field>\n\t\t\t\t\t<label left="0.0" top="90.0" width="45.0" height="15.0" textAlign="AlignRight">Operator:</label>\n\t\t\t\t\t<field left="50.0" top="90.0" width="150.0" height="20.0" fontSize="12" textAlign="AlignLeft">user</field>\n\t\t\t\t\t<label left="145.0" top="90.0" width="45.0" height="15.0" textAlign="AlignRight">Cash desk:</label>\n\t\t\t\t\t<field left="195.0" top="90.0" width="150.0" height="20.0" fontSize="12" textAlign="AlignLeft">cash_desk</field>\n\t\t\t\t\t<label left="0.0" top="110.0" width="45.0" height="15.0" textAlign="AlignRight">Other:</label>\n\t\t\t\t\t<field left="50.0" top="110.0" width="330.0" height="20.0" fontSize="12">other_departments</field>\n\t\t\t\t\t<!-- department copy label -->\n\t\t\t\t\t<rectangle xRadius="4.0" yRadius="4.0" left="220.0" top="0.0" width="160.0" height="37.0" lineWidth="0.5"/>\n\t\t\t\t\t<field left="210.0" top="8.0" width="170.0" height="24.0" fontWeight="Bold" fontSize="18" textAlign="AlignHCenter">department_description</field> \n\t\t\t\t\t<field isVisible="False" left="220.0" top="45.0" width="160.0" height="40.0" barcodeType="Code39" textAlign="AlignHCenter">barcode</field> <!-- code39 barcode -->\n\t\t\t\t\t<field isVisible="True" left="220.0" top="45.0" width="160.0" height="25.0" barcodeType="Code128" textAlign="AlignHCenter">barcode</field> <!-- code128 barcode -->\n\t\t\t\t\t<field isVisible="True" left="220.0" top="70.0" width="160.0" height="10.0" fontWeight="Normal" fontSize="6" textAlign="AlignHCenter">barcode</field> <!-- code128 barcode text-->\n\t\t\t\t\t<!-- detail header -->\n\t\t\t\t\t<rectangle left="0.0" top="135.0" width="380.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<line x1="50.0" y1="135.0" x2="50.0" y2="152.0" lineWidth="0.5" style="SolidLine"/>\n           \t\t\t<label left="5.0" top="138.0" width="50.0" height="15.0" fontWeight="Bold">Quantity</label>\n\t\t\t\t\t<label left="55.0" top="138.0" width="200.0" height="15.0" fontWeight="Bold">Item</label>\n\t\t\t\t</band>\n\t\t\t</groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="30.0" newPageAfter="True" restartPageNumber="True" canGrow="True">\n\t\t\t\t\t<field left="0.0" top="15.0" width="380.0" height="15.0" canGrow="True" fontSize="10" fontWeight="Bold" textAlign="AlignLeft">department_note</field>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n    </groups>\n    <details>\n       <band height="17.0" canGrow="True" isVisible="True">\n\t\t\t<field left="5.0" top="2" width="30.0" height="15.0" format="quantity" textAlign="AlignRight">quantity</field>\n\t\t\t<field left="55.0" top="2" width="320.0" height="15.0" canGrow="True">item</field>\n        </band>\n    </details>\n    <pageFooter>\n        <band height="50.0">\n            <!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<special left="0.0" top="1.0" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.5" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontWeight="Bold" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="220.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="160.0" top="3.0" width="40.0" height="17.0" fontSize="8">Page:</label>\n\t\t\t<special left="200.0" top="3.0" width="35.0" height="17.0" fontSize="8" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="315.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<special left="315.0" top="1.0" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="314.5" top="0.5" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="315.0" top="11.0" width="65.0" height="17.0" fontWeight="Bold" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n\t\t<band height="40.0">\n\t\t\t<execute trigger="Before">\n# hide band if delivery is export\nif record['delivery'] == 'T':\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<!-- First column order/table -->\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Order:</label>\n\t\t\t<field left="40.0" top="0.0" width="50.0" height="15.0">order_number</field>\n\t\t\t<label left="0.0" top="17.0" width="50.0" height="15.0">Table:</label>\n\t\t\t<field left="40.0" top="17.0" width="50.0" height="15.0">table_number</field>\n\t\t\t<!-- Second column order/table -->\n\t\t\t<label left="100.0" top="0.0" width="50.0" height="15.0">Order:</label>\n\t\t\t<field left="140.0" top="0.0" width="50.0" height="15.0">order_number</field>\n\t\t\t<label left="100.0" top="17.0" width="50.0" height="15.0">Table:</label>\n\t\t\t<field left="140.0" top="17.0" width="50.0" height="15.0">table_number</field>\n\t\t\t<!-- Third column order/table -->\n\t\t\t<label left="200.0" top="0.0" width="50.0" height="15.0">Order:</label>\n\t\t\t<field left="240.0" top="0.0" width="50.0" height="15.0">order_number</field>\n\t\t\t<label left="200.0" top="17.0" width="50.0" height="15.0">Table:</label>\n\t\t\t<field left="240.0" top="17.0" width="50.0" height="15.0">table_number</field>\n\t\t\t<!-- Forth column order/table -->\n\t\t\t<label left="300.0" top="0.0" width="50.0" height="15.0">Order:</label>\n\t\t\t<field left="340.0" top="0.0" width="50.0" height="15.0">order_number</field>\n\t\t\t<label left="300.0" top="17.0" width="50.0" height="15.0">Table:</label>\n\t\t\t<field left="340.0" top="17.0" width="50.0" height="15.0">table_number</field>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.51+01	system	2026-12-07 21:05:05.51+01	system	0	30	D	order_standard_A5_department_copy	it_IT	ORDER_DEPARTMENT	Stampa ordine (A5) copia reparto	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa ordine copia reparto</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A5</pageSize>\n        <topMargin type="float">5.0</topMargin>\n        <bottomMargin type="float">5.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\tohd.order_header_department_id AS order_header_department_id,\n    oh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\tohd.department_id,\n\tdep.description,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name,\n\tohd.barcode,\n\tohd.note,\n    ohd.other_departments,\n\tit.description || ' ' || coalesce(olid.variants, ''),\n\tolid.quantity\nFROM order_header_department ohd\nJOIN order_header oh ON ohd.order_header_id = oh.order_header_id\nJOIN event ev ON oh.event_id = ev.event_id\nJOIN order_line_department olid ON ohd.order_header_department_id = olid.order_header_department_id\nJOIN department dep ON ohd.department_id = dep.department_id\nJOIN item it ON olid.item_id = it.item_id\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Id ordine" type="int">oh.order_header_id</condition>\n\t\t\t<condition code="department_id" description="Id reparto" type="int">ohd.department_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>order_header_department_id</fieldName>\n\t\t<fieldName>order_header_id</fieldName>\n        <fieldName>order_number</fieldName>\n        <fieldName>order_date</fieldName>\n        <fieldName>order_time</fieldName>\n        <fieldName>user</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n        <fieldName>delivery</fieldName>\n\t\t<fieldName>department_id</fieldName>\n\t\t<fieldName>department_description</fieldName>\n\t\t<fieldName>table_number</fieldName>\n        <fieldName>covers</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n\t\t<fieldName>barcode</fieldName>\n        <fieldName>department_note</fieldName>\n\t\t<fieldName>other_departments</fieldName>\n\t\t<fieldName>item</fieldName>\n        <fieldName>quantity</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n        <band height="20.0">\n\t\t\t<field left="0.0" top="0.0" width="190.0" height="15.0" fontWeight="Bold" fontSize="6" fontItalic="True" textAlign="AlignLeft">event_description</field>\n\t\t\t<special left="190.0" top="0.0" width="190.0" height="15.0" fontWeight="Bold" fontSize="6" fontItalic="True" textAlign="AlignRight">companyDescription</special>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="order_header_id" reverse="False">\n\t\t</group>\n\t\t<group field="order_header_department_id" reverse="False" newPageAfter="True">\n\t\t\t<groupHeader>\n\t\t\t\t<band height="140.0" canGrow="True">\n\t\t\t\t\t<execute trigger="Before">\nif record['delivery'] == 'A':\n\tband[6].isVisible = True\n\tband[7].isVisible = False\n\tband[8].isVisible = False\n\tband[9].isVisible = False\n\tband[10].isVisible = False\nelse:\n\tband[6].isVisible = False\n\tband[7].isVisible = True\n\tband[8].isVisible = True\n\tband[9].isVisible = True\n\tband[10].isVisible = True\n# no other department\nif record['other_departments'] is None:\n\trecord['other_departments'] = 'Nessuno'\n\t\t\t\t\t</execute>\n           \t\t\t<label left="0.0" top="0.0" width="45.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignLeft">Ordine</label>\n\t\t\t\t\t<field left="0.0" top="12.0" width="50.0" height="20.0" fontWeight="Bold" fontSize="14" textAlign="AlignLeft">order_number</field>\n\t\t\t\t\t<label left="60.0" top="0.0" width="40.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignLeft">Data</label>\n\t\t\t\t\t<field left="60.0" top="12.0" width="80.0" height="20.0" fontWeight="Bold" fontSize="14" textAlign="AlignLeft">order_date</field>\n\t\t\t\t\t<label left="150.0" top="0.0" width="30.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignLeft">Ora</label>\n\t\t\t\t\t<field left="150.0" top="12.0" width="90.0" height="20.0" fontWeight="Bold" fontSize="14" textAlign="AlignLeft" format="hh:mm">order_time</field>\n\t\t\t\t\t<label left="50.0" top="37.0" width="200.0" height="30.0" fontWeight="Bold" fontSize="16">ASPORTO</label>\n\t\t\t\t\t<label left="0.0" top="50.0" width="45.0" height="15.0" textAlign="AlignRight">Tavolo:</label>\n\t\t\t\t\t<field left="50.0" top="50.0" width="70.0" height="20.0" fontWeight="Bold" fontSize="16" textAlign="AlignLeft">table_number</field>\n\t\t\t\t\t<label left="145.0" top="50.0" width="45.0" height="15.0" textAlign="AlignRight">Coperti:</label>\n\t\t\t\t\t<field left="195.0" top="50.0" width="70.0" height="20.0" fontWeight="Bold" fontSize="16" textAlign="AlignLeft">covers</field>\n\t\t\t\t\t<label left="0.0" top="70.0" width="45.0" height="15.0" textAlign="AlignRight">Nome:</label>\n\t\t\t\t\t<field left="50.0" top="70.0" width="170.0" height="20.0" fontSize="12" textAlign="AlignLeft">customer_name</field>\n\t\t\t\t\t<label left="0.0" top="90.0" width="45.0" height="15.0" textAlign="AlignRight">Operatore:</label>\n\t\t\t\t\t<field left="50.0" top="90.0" width="150.0" height="20.0" fontSize="12" textAlign="AlignLeft">user</field>\n\t\t\t\t\t<label left="145.0" top="90.0" width="45.0" height="15.0" textAlign="AlignRight">Cassa:</label>\n\t\t\t\t\t<field left="195.0" top="90.0" width="150.0" height="20.0" fontSize="12" textAlign="AlignLeft">cash_desk</field>\n\t\t\t\t\t<label left="0.0" top="110.0" width="45.0" height="15.0" textAlign="AlignRight">Altri:</label>\n\t\t\t\t\t<field left="50.0" top="110.0" width="330.0" height="20.0" fontSize="12">other_departments</field>\n\t\t\t\t\t<!-- department copy label -->\n\t\t\t\t\t<rectangle xRadius="4.0" yRadius="4.0" left="220.0" top="0.0" width="160.0" height="37.0" lineWidth="0.5"/>\n\t\t\t\t\t<field left="210.0" top="8.0" width="170.0" height="24.0" fontWeight="Bold" fontSize="18" textAlign="AlignHCenter">department_description</field> \n\t\t\t\t\t<field isVisible="False" left="220.0" top="45.0" width="160.0" height="40.0" barcodeType="Code39" textAlign="AlignHCenter">barcode</field> <!-- code39 barcode -->\n\t\t\t\t\t<field isVisible="True" left="220.0" top="45.0" width="160.0" height="25.0" barcodeType="Code128" textAlign="AlignHCenter">barcode</field> <!-- code128 barcode -->\n\t\t\t\t\t<field isVisible="True" left="220.0" top="70.0" width="160.0" height="10.0" fontWeight="Normal" fontSize="6" textAlign="AlignHCenter">barcode</field> <!-- code128 barcode text-->\n\t\t\t\t\t<!-- detail header -->\n\t\t\t\t\t<rectangle left="0.0" top="135.0" width="380.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<line x1="50.0" y1="135.0" x2="50.0" y2="152.0" lineWidth="0.5" style="SolidLine"/>\n           \t\t\t<label left="5.0" top="138.0" width="50.0" height="15.0" fontWeight="Bold">Quantità</label>\n\t\t\t\t\t<label left="55.0" top="138.0" width="200.0" height="15.0" fontWeight="Bold">Articolo</label>\n\t\t\t\t</band>\n\t\t\t</groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="30.0" newPageAfter="True" restartPageNumber="True" canGrow="True">\n\t\t\t\t\t<field left="0.0" top="15.0" width="380.0" height="15.0" canGrow="True" fontSize="10" fontWeight="Bold" textAlign="AlignLeft">department_note</field>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n    </groups>\n    <details>\n       <band height="17.0" canGrow="True" isVisible="True">\n\t\t\t<field left="5.0" top="2" width="30.0" height="15.0" format="quantity" textAlign="AlignRight">quantity</field>\n\t\t\t<field left="55.0" top="2" width="320.0" height="15.0" canGrow="True">item</field>\n        </band>\n    </details>\n    <pageFooter>\n        <band height="50.0">\n            <!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<special left="0.0" top="1.0" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.5" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontWeight="Bold" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="220.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="160.0" top="3.0" width="40.0" height="17.0" fontSize="8">Pagina:</label>\n\t\t\t<special left="200.0" top="3.0" width="35.0" height="17.0" fontSize="8" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="315.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<special left="315.0" top="1.0" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="314.5" top="0.5" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="315.0" top="11.0" width="65.0" height="17.0" fontWeight="Bold" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n\t\t<band height="40.0">\n\t\t\t<execute trigger="Before">\n# hide band if delivery is export\nif record['delivery'] == 'T':\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<!-- First column order/table -->\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Ordine:</label>\n\t\t\t<field left="40.0" top="0.0" width="50.0" height="15.0">order_number</field>\n\t\t\t<label left="0.0" top="17.0" width="50.0" height="15.0">Tavolo:</label>\n\t\t\t<field left="40.0" top="17.0" width="50.0" height="15.0">table_number</field>\n\t\t\t<!-- Second column order/table -->\n\t\t\t<label left="100.0" top="0.0" width="50.0" height="15.0">Ordine:</label>\n\t\t\t<field left="140.0" top="0.0" width="50.0" height="15.0">order_number</field>\n\t\t\t<label left="100.0" top="17.0" width="50.0" height="15.0">Tavolo:</label>\n\t\t\t<field left="140.0" top="17.0" width="50.0" height="15.0">table_number</field>\n\t\t\t<!-- Third column order/table -->\n\t\t\t<label left="200.0" top="0.0" width="50.0" height="15.0">Ordine:</label>\n\t\t\t<field left="240.0" top="0.0" width="50.0" height="15.0">order_number</field>\n\t\t\t<label left="200.0" top="17.0" width="50.0" height="15.0">Tavolo:</label>\n\t\t\t<field left="240.0" top="17.0" width="50.0" height="15.0">table_number</field>\n\t\t\t<!-- Forth column order/table -->\n\t\t\t<label left="300.0" top="0.0" width="50.0" height="15.0">Ordine:</label>\n\t\t\t<field left="340.0" top="0.0" width="50.0" height="15.0">order_number</field>\n\t\t\t<label left="300.0" top="17.0" width="50.0" height="15.0">Tavolo:</label>\n\t\t\t<field left="340.0" top="17.0" width="50.0" height="15.0">table_number</field>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.515+01	system	2026-12-07 21:05:05.515+01	system	0	31	D	order_TM20_department_copy	en_US	ORDER_DEPARTMENT	Order report (TM20) department copy	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Order report department copy</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">Custom</pageSize>\n\t\t<pageWidth type="int">227</pageWidth><!-- size must be set in printer driver -->\n\t\t<pageHeight type="int">842</pageHeight><!-- size must be set in printer driver -->\n\t\t<pageLayoutMode type="str">Standard</pageLayoutMode>\n\t\t<ignoreWarningOnSetPageLayout type="bool">True</ignoreWarningOnSetPageLayout>\n        <topMargin type="float">0.0</topMargin>\n        <bottomMargin type="float">0.0</bottomMargin>\n        <leftMargin type="float">0.0</leftMargin>\n        <rightMargin type="float">0.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\tohd.order_header_department_id AS order_header_department_id,\n    oh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\tohd.department_id,\n\tdep.description,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name,\n\tohd.barcode,\n\tohd.note,\n    ohd.other_departments,\n\tit.description || ' ' || coalesce(olid.variants, ''),\n\tolid.quantity\nFROM order_header_department ohd\nJOIN order_header oh ON ohd.order_header_id = oh.order_header_id\nJOIN event ev ON oh.event_id = ev.event_id\nJOIN order_line_department olid ON ohd.order_header_department_id = olid.order_header_department_id\nJOIN department dep ON ohd.department_id = dep.department_id\nJOIN item it ON olid.item_id = it.item_id\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Order Id" type="int">oh.order_header_id</condition>\n\t\t\t<condition code="department_id" description="Department Id" type="int">ohd.department_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>order_header_department_id</fieldName>\n\t\t<fieldName>order_header_id</fieldName>\n        <fieldName>order_number</fieldName>\n        <fieldName>order_date</fieldName>\n        <fieldName>order_time</fieldName>\n        <fieldName>user</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n        <fieldName>delivery</fieldName>\n\t\t<fieldName>department_id</fieldName>\n\t\t<fieldName>department_description</fieldName>\n\t\t<fieldName>table_number</fieldName>\n        <fieldName>covers</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n\t\t<fieldName>barcode</fieldName>\n        <fieldName>department_note</fieldName>\n\t\t<fieldName>other_departments</fieldName>\n\t\t<fieldName>item</fieldName>\n        <fieldName>quantity</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n         <band height="40.0">\n\t\t\t<field left="0.0" top="0.0" width="227.0" height="15.0" fontSize="10" fontWeight="Bold" fontItalic="True" textAlign="AlignLeft">event_description</field>\n\t\t\t<special left="0.0" top="15.0" width="227.0" height="15.0" fontSize="10" fontItalic="True" textAlign="AlignLeft">companyDescription</special>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="order_header_id" reverse="False">\n\t\t</group>\n\t\t<group field="order_header_department_id" reverse="False">\n\t\t\t<groupHeader>\n\t\t\t\t<band height="130.0" canGrow="True">\n\t\t\t\t\t<execute trigger="Before">\n# set order information\nband[0].value = f"Order {record['order_number'] or ''} Date {record['order_date'].toString('MM.dd.yyyy')} Time {record['order_time'].toString('hh:mm')}"\n\n# set cash desk and user\nband[1].value = f"Cash desk: {record['cash_desk'] or ''}/{record['user'] or ''}"\n\n# set table/covers/name base on delivery type\nif record['delivery'] == 'T':\n\tband[2].value = f"Table: {record['table_number'] or ''} Seats: {record['covers'] or ''} Name: {record['customer_name'] or ''}"\nelse:\n\tband[2].value = f"TAKE-AWAY Name: {record['customer_name']}"\n\n# set other departments if any\nif record['other_departments']:\n\tband[5].value = f"Other: {record['other_departments'] or ''}"\nelse:\n\tband[5].value = "No other department"\n\t\t\t\t\t</execute>\n           \t\t\t<label left="0.0" top="0.0" width="227.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">replaced text</label> <!-- order reference -->\n\t\t\t\t\t<label left="0.0" top="15.0" width="147.0" height="15.0" textAlign="AlignLeft">replaced text</label> <!-- cash desk and user -->\n\t\t\t\t\t<label left="0.0" top="30.0" width="227.0" height="15.0">replaced text</label> <!-- table/covers/name -->\n\t\t\t\t\t<label left="0.0" top="45.0" width="60.0" height="15.0" fontWeight="Bold">Copy:</label>\n\t\t\t\t\t<field left="60.0" top="45.0" width="167.0" height="15.0" fontWeight="Bold">department_description</field> <!-- department copy label -->\n\t\t\t\t\t<label left="0.0" top="60.0" width="227.0" height="15.0">replaced text</label> <!-- other departments -->\n\t\t\t\t\t<field isVisible="True" left="10.0" top="75.0" width="207.0" height="25.0" barcodeType="Code128" textAlign="AlignHCenter">barcode</field> <!-- code128 barcode -->\n\t\t\t\t\t<field isVisible="True" left="10.0" top="105.0" width="207.0" height="8.0" fontWeight="Normal" fontSize="6" textAlign="AlignHCenter">barcode</field> <!-- code128 barcode text-->\n\t\t\t\t\t<!-- detail header -->\n           \t\t\t<label left="0.0" top="115.0" width="30.0" height="10.0" fontWeight="Bold" textAlign="AlignRight">Q.ty</label>\n\t\t\t\t\t<label left="40.0" top="115.0" width="150.0" height="10.0" fontWeight="Bold"  textAlign="AlignLeft">Item</label>\n\t\t\t\t\t<line x1="0.0" y1="128.0" x2="227.0" y2="128.0" lineWidth="1.0"/>\n\t\t\t\t</band>\n\t\t\t</groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="0.0" canGrow="True">\n\t\t\t\t\t<line x1="0.0" y1="5.0" x2="227.0" y2="5.0" lineWidth="1.0"/>\n\t\t\t\t\t<field left="0.0" top="10.0" width="80.0" height="10.0" fontSize="8" fontWeight="Bold" textAlign="AlignLeft" canGrow="True">department_note</field>\n\t\t\t\t</band>\n\t\t\t\t<band height="60.0" canGrow="False">\n\t\t\t\t\t<label left="0.0" top="10.0" width="40.0" height="20.0">Order:</label>\n\t\t\t\t\t<field left="42.0" top="10.0" width="38.0" height="20.0">order_number</field>\n\t\t\t\t\t<label left="80.0" top="10.0" width="40.0" height="20.0">Table:</label>\n\t\t\t\t\t<field left="120.0" top="10.0" width="87.0" height="20.0">table_number</field>\n\t\t\t\t\t<label left="0.0" top="40.0" width="40.0" height="20.0">Order:</label>\n\t\t\t\t\t<field left="42.0" top="40.0" width="38.0" height="20.0">order_number</field>\n\t\t\t\t\t<label left="80.0" top="40.0" width="40.0" height="20.0">Table:</label>\n\t\t\t\t\t<field left="120.0" top="40.0" width="87.0" height="20.0">table_number</field>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n    </groups>\n    <details>\n       <band height="15.0" canGrow="True" isVisible="True">\n\t\t\t<field left="0.0" top="0.0" width="30.0" height="15.0" format="quantity" textAlign="AlignRight">quantity</field>\n\t\t\t<field left="40.0" top="0.0" width="187.0" height="15.0" canGrow="True" textAlign="AlignLeft">item</field>\n        </band>\n    </details>\n    <pageFooter>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.517+01	system	2026-12-07 21:05:05.517+01	system	0	32	D	order_TM20_department_copy	it_IT	ORDER_DEPARTMENT	Stampa ordine (TM20) copia reparti	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa ordine copia reparti</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">Custom</pageSize>\n\t\t<pageWidth type="int">227</pageWidth> <!-- size must be set in printer driver -->\n\t\t<pageHeight type="int">842</pageHeight> <!-- size must be set in printer driver -->\n\t\t<pageLayoutMode type="str">Standard</pageLayoutMode>\n\t\t<ignoreWarningOnSetPageLayout type="bool">True</ignoreWarningOnSetPageLayout>\n        <topMargin type="float">0.0</topMargin>\n        <bottomMargin type="float">0.0</bottomMargin>\n        <leftMargin type="float">0.0</leftMargin>\n        <rightMargin type="float">0.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\tohd.order_header_department_id AS order_header_department_id,\n    oh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\tohd.department_id,\n\tdep.description,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name,\n\tohd.barcode,\n\tohd.note,\n    ohd.other_departments,\n\tit.description || ' ' || coalesce(olid.variants, ''),\n\tolid.quantity\nFROM order_header_department ohd\nJOIN order_header oh ON ohd.order_header_id = oh.order_header_id\nJOIN event ev ON oh.event_id = ev.event_id\nJOIN order_line_department olid ON ohd.order_header_department_id = olid.order_header_department_id\nJOIN department dep ON ohd.department_id = dep.department_id\nJOIN item it ON olid.item_id = it.item_id\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Id Ordine" type="int">oh.order_header_id</condition>\n\t\t\t<condition code="department_id" description="Id Reparto" type="int">ohd.department_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>order_header_department_id</fieldName>\n\t\t<fieldName>order_header_id</fieldName>\n        <fieldName>order_number</fieldName>\n        <fieldName>order_date</fieldName>\n        <fieldName>order_time</fieldName>\n        <fieldName>user</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n        <fieldName>delivery</fieldName>\n\t\t<fieldName>department_id</fieldName>\n\t\t<fieldName>department_description</fieldName>\n\t\t<fieldName>table_number</fieldName>\n        <fieldName>covers</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n\t\t<fieldName>barcode</fieldName>\n        <fieldName>department_note</fieldName>\n\t\t<fieldName>other_departments</fieldName>\n\t\t<fieldName>item</fieldName>\n        <fieldName>quantity</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n         <band height="40.0">\n\t\t\t<field left="0.0" top="0.0" width="227.0" height="15.0" fontSize="10" fontWeight="Bold" fontItalic="True" textAlign="AlignLeft">event_description</field>\n\t\t\t<special left="0.0" top="15.0" width="227.0" height="15.0" fontSize="10" fontItalic="True" textAlign="AlignLeft">companyDescription</special>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="order_header_id" reverse="False">\n\t\t</group>\n\t\t<group field="order_header_department_id" reverse="False">\n\t\t\t<groupHeader>\n\t\t\t\t<band height="130.0" canGrow="True">\n\t\t\t\t\t<execute trigger="Before">\n# set order information\nband[0].value = f"Ordine {record['order_number'] or ''} Data {record['order_date'].toString('dd/MM/yyyy')} Ora {record['order_time'].toString('hh:mm')}"\n\n# set cash desk and user\nband[1].value = f"Cassa: {record['cash_desk'] or ''} / {record['user'] or ''}"\n\n# set table/covers/name base on delivery type\nif record['delivery'] == 'T':\n\tband[2].value = f"Tavolo: {record['table_number'] or ''} Coperti: {record['covers'] or ''} Nome: {record['customer_name'] or ''}"\nelse:\n\tband[2].value = f"ASPORTO Nome: {record['customer_name']}"\n\n# set other departments if any\nif record['other_departments']:\n\tband[5].value = f"Altri: {record['other_departments'] or ''}"\nelse:\n\tband[5].value = "Nessun altro reparto"\n\t\t\t\t\t</execute>\n           \t\t\t<label left="0.0" top="0.0" width="227.0" height="15.0" fontWeight="Bold" textAlign="AlignLeft">replaced text</label> <!-- order reference -->\n\t\t\t\t\t<label left="0.0" top="15.0" width="147.0" height="15.0" textAlign="AlignLeft">replaced text</label> <!-- cash desk and user -->\n\t\t\t\t\t<label left="0.0" top="30.0" width="227.0" height="15.0">replaced text</label> <!-- table/covers/name -->\n\t\t\t\t\t<label left="0.0" top="45.0" width="60.0" height="15.0" fontWeight="Bold">Copia:</label>\n\t\t\t\t\t<field left="60.0" top="45.0" width="167.0" height="15.0" fontWeight="Bold">department_description</field> <!-- department copy label -->\n\t\t\t\t\t<label left="0.0" top="60.0" width="227.0" height="15.0">replaced text</label> <!-- other departments -->\n\t\t\t\t\t<field isVisible="True" left="10.0" top="75.0" width="207.0" height="30.0" barcodeType="Code128" textAlign="AlignHCenter">barcode</field> <!-- code128 barcode -->\n\t\t\t\t\t<field isVisible="True" left="10.0" top="105.0" width="207.0" height="8.0" fontWeight="Normal" fontSize="6" textAlign="AlignHCenter">barcode</field> <!-- code128 barcode text-->\n\t\t\t\t\t<!-- detail header -->\n           \t\t\t<label left="0.0" top="115.0" width="30.0" height="10.0" fontWeight="Bold" textAlign="AlignRight">Q.tà</label>\n\t\t\t\t\t<label left="40.0" top="115.0" width="150.0" height="10.0" fontWeight="Bold"  textAlign="AlignLeft">Articolo</label>\n\t\t\t\t\t<line x1="0.0" y1="128.0" x2="227.0" y2="128.0" lineWidth="1.0"/>\n\t\t\t\t</band>\n\t\t\t</groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="0.0" canGrow="True">\n\t\t\t\t\t<line x1="0.0" y1="5.0" x2="227.0" y2="5.0" lineWidth="1.0"/>\n\t\t\t\t\t<field left="0.0" top="10.0" width="80.0" height="10.0" fontSize="8" fontWeight="Bold" textAlign="AlignLeft" canGrow="True">department_note</field>\n\t\t\t\t</band>\n\t\t\t\t<band height="60.0" canGrow="False">\n\t\t\t\t\t<label left="0.0" top="10.0" width="40.0" height="20.0">Ordine:</label>\n\t\t\t\t\t<field left="42.0" top="10.0" width="38.0" height="20.0">order_number</field>\n\t\t\t\t\t<label left="80.0" top="10.0" width="40.0" height="20.0">Tavolo:</label>\n\t\t\t\t\t<field left="120.0" top="10.0" width="87.0" height="20.0">table_number</field>\n\t\t\t\t\t<label left="0.0" top="40.0" width="40.0" height="20.0">Ordine:</label>\n\t\t\t\t\t<field left="42.0" top="40.0" width="38.0" height="20.0">order_number</field>\n\t\t\t\t\t<label left="80.0" top="40.0" width="40.0" height="20.0">Tavolo:</label>\n\t\t\t\t\t<field left="120.0" top="40.0" width="87.0" height="20.0">table_number</field>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n    </groups>\n    <details>\n       <band height="15.0" canGrow="True" isVisible="True">\n\t\t\t<field left="0.0" top="0.0" width="30.0" height="15.0" format="quantity" textAlign="AlignRight">quantity</field>\n\t\t\t<field left="40.0" top="0.0" width="187.0" height="15.0" canGrow="True" textAlign="AlignLeft">item</field>\n        </band>\n    </details>\n    <pageFooter>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.52+01	system	2026-12-07 21:05:05.52+01	system	0	33	D	order_A4ST_cover_copy	en_US	ORDER_COVER	Order report (A4 stripe) cover copy	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Order report cover copy</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\toh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name\nFROM order_header oh\nJOIN event ev ON oh.event_id = ev.event_id\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Order Id" type="int">oh.order_header_id</condition>\n\t\t\t<condition code="delivery_type" description="Delivery Type" type="str">oh.delivery</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>order_id</fieldName>\n\t\t<fieldName>order_number</fieldName>\n\t\t<fieldName>order_date</fieldName>\n\t\t<fieldName>order_time</fieldName>\n\t\t<fieldName>user</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n\t\t<fieldName>delivery</fieldName>\n\t\t<fieldName>table_number</fieldName>\n\t\t<fieldName>covers</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n    </columns>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<special left="140.0" top="0.0" width="260.0" height="22.0" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">companyDescription</special>\n\t\t\t<field left="140.0" top="27.0" width="260.0" height="18.0" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">event_description</field>\n\t\t</band>\n    </pageHeader>\n    <details>\n\t\t<band height="120.0" canGrow="True">\n\t\t\t<execute trigger="Before">\n# set order information\nband[0].value = 'Order ' + str(record['order_number']) + '  Date ' + record['order_date'].toString('dd/MM/yyyy') + ' Time ' + record['order_time'].toString('hh:mm')\n\t\t\t</execute>\n           \t<label left="140.0" top="0.0" width="260.0" height="30.0" color="darkBlue" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignLeft">replaced text</label> <!-- order number and date -->\n\t\t\t<label left="140.0" top="40.0" width="130.0" height="30.0" fontSize="16" textAlign="AlignRight">Table:</label>\n\t\t\t<field left="275.0" top="40.0" width="100.0" height="30.0" fontWeight="Bold" fontSize="16" textAlign="AlignLeft">table_number</field>\n\t\t\t<label left="140.0" top="80.0" width="130.0" height="30.0" fontSize="16" textAlign="AlignRight">Name:</label>\n\t\t\t<field left="275.0" top="80.0" width="100.0" height="30.0" fontWeight="Bold" fontSize="16" textAlign="AlignLeft">customer_name</field>\n\t\t\t<label left="140.0" top="120.0" width="130.0" height="40.0" fontSize="24" textAlign="AlignRight">Covers:</label> \n\t\t\t<field left="275.0" top="120.0" width="100.0" height="40.0" fontWeight="Bold" fontSize="24" textAlign="AlignLeft">covers</field>\n\t\t\t<label left="140.0" top="180.0" width="130.0" height="30.0" fontSize="16" textAlign="AlignRight">Cash desk:</label>\n\t\t\t<field left="275.0" top="180.0" width="100.0" height="30.0" fontWeight="Bold" fontSize="16" textAlign="AlignLeft">cash_desk</field>\n\t\t\t<label left="140.0" top="220.0" width="130.0" height="30.0" fontSize="16" textAlign="AlignRight">Operator:</label>\n\t\t\t<field left="275.0" top="220.0" width="100.0" height="30.0" fontWeight="Bold" fontSize="16" textAlign="AlignLeft">user</field>\t\n\t\t\n        </band>\n    </details>\n    <pageFooter>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.523+01	system	2026-12-07 21:05:05.523+01	system	0	34	D	order_A4ST_cover_copy	it_IT	ORDER_COVER	Stampa ordine (A4 fascia) copia coperti	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa ordine copia coperti</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">15.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\toh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name\nFROM order_header oh\nJOIN event ev ON oh.event_id = ev.event_id\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Id Ordine" type="int">oh.order_header_id</condition>\n\t\t\t<condition code="delivery_type" description="Tipo consegna" type="str">oh.delivery</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>order_id</fieldName>\n\t\t<fieldName>order_number</fieldName>\n\t\t<fieldName>order_date</fieldName>\n\t\t<fieldName>order_time</fieldName>\n\t\t<fieldName>user</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n\t\t<fieldName>delivery</fieldName>\n\t\t<fieldName>table_number</fieldName>\n\t\t<fieldName>covers</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n    </columns>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<special left="140.0" top="0.0" width="260.0" height="22.0" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">companyDescription</special>\n\t\t\t<field left="140.0" top="27.0" width="260.0" height="18.0" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">event_description</field>\n\t\t</band>\n    </pageHeader>\n    <details>\n\t\t<band height="120.0" canGrow="True">\n\t\t\t<execute trigger="Before">\n# set order information\nband[0].value = 'Ordine ' + str(record['order_number']) + '  Data ' + record['order_date'].toString('dd/MM/yyyy') + ' Ora ' + record['order_time'].toString('hh:mm')\n\t\t\t</execute>\n           \t<label left="140.0" top="0.0" width="260.0" height="30.0" color="darkBlue" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignLeft">replaced text</label> <!-- order number and date -->\n\t\t\t<label left="140.0" top="40.0" width="130.0" height="30.0" fontSize="16" textAlign="AlignRight">Tavolo:</label>\n\t\t\t<field left="275.0" top="40.0" width="100.0" height="30.0" fontWeight="Bold" fontSize="16" textAlign="AlignLeft">table_number</field>\n\t\t\t<label left="140.0" top="80.0" width="130.0" height="30.0" fontSize="16" textAlign="AlignRight">Nome:</label>\n\t\t\t<field left="275.0" top="80.0" width="100.0" height="30.0" fontWeight="Bold" fontSize="16" textAlign="AlignLeft">customer_name</field>\n\t\t\t<label left="140.0" top="120.0" width="130.0" height="40.0" fontSize="24" textAlign="AlignRight">Coperti:</label> \n\t\t\t<field left="275.0" top="120.0" width="100.0" height="40.0" fontWeight="Bold" fontSize="24" textAlign="AlignLeft">covers</field>\n\t\t\t<label left="140.0" top="180.0" width="130.0" height="30.0" fontSize="16" textAlign="AlignRight">Cassa:</label>\n\t\t\t<field left="275.0" top="180.0" width="100.0" height="30.0" fontWeight="Bold" fontSize="16" textAlign="AlignLeft">cash_desk</field>\n\t\t\t<label left="140.0" top="220.0" width="130.0" height="30.0" fontSize="16" textAlign="AlignRight">Operatore:</label>\n\t\t\t<field left="275.0" top="220.0" width="100.0" height="30.0" fontWeight="Bold" fontSize="16" textAlign="AlignLeft">user</field>\t\n\t\t\n        </band>\n    </details>\n    <pageFooter>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.524+01	system	2026-12-07 21:05:05.524+01	system	0	35	D	order_standard_A5_cover_copy	en_US	ORDER_COVER	Order report (A5) covers copy	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Order report covers copy</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A5</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">20.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\toh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name\nFROM order_header oh\nJOIN event ev ON oh.event_id = ev.event_id\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Order Id" type="int">oh.order_header_id</condition>\n\t\t\t<condition code="delivery_type" description="Delivery Type" type="str">oh.delivery</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>order_id</fieldName>\n\t\t<fieldName>order_number</fieldName>\n\t\t<fieldName>order_date</fieldName>\n\t\t<fieldName>order_time</fieldName>\n\t\t<fieldName>user</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n\t\t<fieldName>delivery</fieldName>\n\t\t<fieldName>table_number</fieldName>\n\t\t<fieldName>covers</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n        <band height="20.0">\n\t\t\t<field left="0.0" top="0.0" width="190.0" height="15.0" fontWeight="Bold" fontSize="6" fontItalic="True" textAlign="AlignLeft">event_description</field>\n\t\t\t<special left="190.0" top="0.0" width="190.0" height="15.0" fontWeight="Bold" fontSize="6" fontItalic="True" textAlign="AlignRight">companyDescription</special>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n    </groups>\n    <details>\n\t\t<band height="300.0" newPageAfter="True" restartPageNumber="True">\n           \t<label left="0.0" top="0.0" width="50.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignLeft">Order</label>\n\t\t\t<field left="0.0" top="12.0" width="50.0" height="20.0" fontWeight="Bold" fontSize="14" textAlign="AlignLeft">order_number</field>\n\t\t\t<label left="60.0" top="0.0" width="40.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignLeft">Date</label>\n\t\t\t<field left="60.0" top="12.0" width="80.0" height="20.0" fontWeight="Bold" fontSize="14" textAlign="AlignLeft">order_date</field>\n\t\t\t<label left="150.0" top="0.0" width="30.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignLeft">Time</label>\n\t\t\t<field left="150.0" top="12.0" width="90.0" height="20.0" fontWeight="Bold" fontSize="14" textAlign="AlignLeft" format="hh:mm">order_time</field>\n\t\t\t<!-- covers copy label -->\n\t\t\t<rectangle xRadius="2.0" yRadius="2.0" left="220.0" top="0.0" width="160.0" height="37.0" lineWidth="0.5"/>\n\t\t\t<label left="220.0" top="8.0" width="160.0" height="24.0" fontWeight="Bold" fontSize="14" textAlign="AlignHCenter">Covers Copy</label>\n\t\t\t<!-- covers header and detail -->\n\t\t\t<label left="0.0" top="90.0" width="150.0" height="25.0" fontSize="12" textAlign="AlignRight">Cash desk:</label>\n\t\t\t<field left="170.0" top="90.0" width="250.0" height="25.0" fontSize="14" textAlign="AlignLeft">cash_desk</field>\n\t\t\t<label left="0.0" top="120.0" width="150.0" height="25.0" fontSize="12" textAlign="AlignRight">Operator:</label>\n\t\t\t<field left="170.0" top="120.0" width="250.0" height="25.0" fontSize="14" textAlign="AlignLeft">user</field>\n           \t<label left="0.0" top="150.0" width="150.0" height="25.0" fontSize="12" textAlign="AlignRight">Table:</label>\n\t\t\t<field left="170.0" top="150.0" width="250.0" height="25.0" fontSize="14" textAlign="AlignLeft">table_number</field>\n\t\t\t<field left="170.0" top="180.0" width="250.0" height="25.0" fontSize="14" textAlign="AlignLeft">customer_name</field>\n\t\t\t<label left="0.0" top="210.0" width="150.0" height="25.0" fontSize="12" textAlign="AlignRight">Covers:</label>\n\t\t\t<field left="170.0" top="210.0" width="250.0" height="25.0" fontSize="14" textAlign="AlignLeft">covers</field>\n\t\t</band>\n    </details>\n    <pageFooter>\n\t\t<band height="40.0">\n            <!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<special left="0.0" top="1.0" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.5" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontWeight="Bold" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="220.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="170.0" top="3.0" width="30.0" height="17.0" fontSize="8">Page:</label>\n\t\t\t<special left="200.0" top="3.0" width="35.0" height="17.0" fontSize="8" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="315.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<special left="315.0" top="1.0" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="314.5" top="0.5" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="315.0" top="11.0" width="65.0" height="17.0" fontWeight="Bold" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.526+01	system	2026-12-07 21:05:05.526+01	system	0	36	D	order_standard_A5_cover_copy	it_IT	ORDER_COVER	Stampa ordine (A5) copia coperti	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa ordine copia coperti</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A5</pageSize>\n        <topMargin type="float">15.0</topMargin>\n        <bottomMargin type="float">20.0</bottomMargin>\n        <leftMargin type="float">15.0</leftMargin>\n        <rightMargin type="float">15.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\toh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name\nFROM order_header oh\nJOIN event ev ON oh.event_id = ev.event_id\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Id ordine" type="int">oh.order_header_id</condition>\n\t\t\t<condition code="delivery_type" description="Tipo consegna" type="str">oh.delivery</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>order_id</fieldName>\n\t\t<fieldName>order_number</fieldName>\n\t\t<fieldName>order_date</fieldName>\n\t\t<fieldName>order_time</fieldName>\n\t\t<fieldName>user</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n\t\t<fieldName>delivery</fieldName>\n\t\t<fieldName>table_number</fieldName>\n\t\t<fieldName>covers</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n        <band height="20.0">\n\t\t\t<field left="0.0" top="0.0" width="190.0" height="15.0" fontWeight="Bold" fontSize="6" fontItalic="True" textAlign="AlignLeft">event_description</field>\n\t\t\t<special left="190.0" top="0.0" width="190.0" height="15.0" fontWeight="Bold" fontSize="6" fontItalic="True" textAlign="AlignRight">companyDescription</special>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n    </groups>\n    <details>\n\t\t<band height="300.0" newPageAfter="True" restartPageNumber="True">\n           \t<label left="0.0" top="0.0" width="50.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignLeft">Ordine</label>\n\t\t\t<field left="0.0" top="12.0" width="50.0" height="20.0" fontWeight="Bold" fontSize="14" textAlign="AlignLeft">order_number</field>\n\t\t\t<label left="60.0" top="0.0" width="40.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignLeft">Data</label>\n\t\t\t<field left="60.0" top="12.0" width="80.0" height="20.0" fontWeight="Bold" fontSize="14" textAlign="AlignLeft">order_date</field>\n\t\t\t<label left="150.0" top="0.0" width="30.0" height="15.0" fontWeight="Bold" fontSize="10" textAlign="AlignLeft">Ora</label>\n\t\t\t<field left="150.0" top="12.0" width="90.0" height="20.0" fontWeight="Bold" fontSize="14" textAlign="AlignLeft" format="hh:mm">order_time</field>\n\t\t\t<!-- covers copy label -->\n\t\t\t<rectangle xRadius="2.0" yRadius="2.0" left="220.0" top="0.0" width="160.0" height="37.0" lineWidth="0.5"/>\n\t\t\t<label left="220.0" top="8.0" width="160.0" height="24.0" fontWeight="Bold" fontSize="14" textAlign="AlignHCenter">Copia Coperti</label>\n\t\t\t<!-- covers header and detail -->\n\t\t\t<label left="0.0" top="90.0" width="150.0" height="25.0" fontSize="12" textAlign="AlignRight">Cassa:</label>\n\t\t\t<field left="170.0" top="90.0" width="250.0" height="25.0" fontSize="14" textAlign="AlignLeft">cash_desk</field>\n\t\t\t<label left="0.0" top="120.0" width="150.0" height="25.0" fontSize="12" textAlign="AlignRight">Operatore:</label>\n\t\t\t<field left="170.0" top="120.0" width="250.0" height="25.0" fontSize="14" textAlign="AlignLeft">user</field>\n           \t<label left="0.0" top="150.0" width="150.0" height="25.0" fontSize="12" textAlign="AlignRight">Tavolo:</label>\n\t\t\t<field left="170.0" top="150.0" width="250.0" height="25.0" fontSize="14" textAlign="AlignLeft">table_number</field>\n\t\t\t<field left="170.0" top="180.0" width="250.0" height="25.0" fontSize="14" textAlign="AlignLeft">customer_name</field>\n\t\t\t<label left="0.0" top="210.0" width="150.0" height="25.0" fontSize="12" textAlign="AlignRight">Coperti:</label>\n\t\t\t<field left="170.0" top="210.0" width="250.0" height="25.0" fontSize="14" textAlign="AlignLeft">covers</field>\n\t\t</band>\n    </details>\n    <pageFooter>\n\t\t<band height="40.0">\n            <!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<special left="0.0" top="1.0" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.5" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontWeight="Bold" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="220.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="160.0" top="3.0" width="40.0" height="17.0" fontSize="8">Pagina:</label>\n\t\t\t<special left="200.0" top="3.0" width="35.0" height="17.0" fontSize="8" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="315.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<special left="315.0" top="1.0" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="314.5" top="0.5" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" fontSize="7" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="315.0" top="11.0" width="65.0" height="17.0" fontWeight="Bold" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.528+01	system	2026-12-07 21:05:05.528+01	system	0	37	D	order_TM20_cover_copy	en_US	ORDER_COVER	Order report (TM20) cover copy	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Order report covers copy</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">Custom</pageSize>\n\t\t<pageWidth type="int">227</pageWidth> <!-- size must be set in printer driver -->\n\t\t<pageHeight type="int">842</pageHeight> <!-- size must be set in printer driver -->\n\t\t<pageLayoutMode type="str">Standard</pageLayoutMode>\n\t\t<ignoreWarningOnSetPageLayout type="bool">True</ignoreWarningOnSetPageLayout>\n        <topMargin type="float">0.0</topMargin>\n        <bottomMargin type="float">0.0</bottomMargin>\n        <leftMargin type="float">0.0</leftMargin>\n        <rightMargin type="float">0.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\toh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name\nFROM order_header oh\nJOIN event ev ON oh.event_id= ev.event_id\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Order Id" type="int">oh.order_header_id</condition>\n\t\t\t<condition code="delivery_type" description="Delivery Type" type="str">oh.delivery</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>order_id</fieldName>\n\t\t<fieldName>order_number</fieldName>\n\t\t<fieldName>order_date</fieldName>\n\t\t<fieldName>order_time</fieldName>\n\t\t<fieldName>user</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n\t\t<fieldName>delivery</fieldName>\n\t\t<fieldName>table_number</fieldName>\n\t\t<fieldName>covers</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n        <band height="35.0">\n\t\t\t<special left="0.0" top="0.0" width="227.0" height="15.0" fontItalic="True" textAlign="AlignHCenter">companyDescription</special>\n\t\t\t<field left="0.0" top="15.0" width="227.0" height="15.0" fontWeight="Bold" fontItalic="True" textAlign="AlignHCenter">event_description</field>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n    </groups>\n    <details>\n\t\t<band height="125.0"  newPageAfter="True">\n\t\t\t<execute trigger="Before">\n# set order information\nband[0].value = f"Order {record['order_number'] or ''} Date {record['order_date'].toString('MM.dd.yyyy')} Time {record['order_time'].toString('hh:mm')}"\n\n# set cash desk and user\nband[2].value = f"Cash desk: {record['cash_desk'] or ''}/{record['user'] or ''}"\n\n# set table number and customer name\nlst = []\nif record['table_number'] is not None: lst.append(record['table_number'])\nif record['customer_name'] is not None: lst.append(record['customer_name'])\nband[4].value = "/".join(lst)\n\t\t\t</execute>\n           \t<label left="0.0" top="0.0" width="227.0" height="15.0" fontWeight="Bold" fontItalic="True" textAlign="AlignLeft">replaced text</label> <!-- order number -->\n\t\t\t<label left="0.0" top="20.0" width="227.0" height="15.0" fontWeight="Bold">Copy: covers</label>\n\t\t\t<!-- covers header and detail -->\n\t\t\t<label left="0.0" top="40.0" width="227.0" height="20.0">replaced text</label> <!-- cash desk and user -->\n           \t<label left="0.0" top="60.0" width="50.0" height="20.0">Table:</label>\n\t\t\t<label left="55.0" top="60.0" width="45.0" height="20.0">replaced text</label>\n\t\t\t<label left="0.0" top="80.0" width="50.0" height="20.0">Coperti:</label>\n\t\t\t<field left="55.0" top="80.0" width="145.0" height="20.0">covers</field>\n        </band>\n    </details>\n    <pageFooter>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.532+01	system	2026-12-07 21:05:05.532+01	system	0	38	D	order_TM20_cover_copy	it_IT	ORDER_COVER	Stampa Ordine (TM20) copia coperti	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa ordine copia coperti</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">Custom</pageSize>\n\t\t<pageWidth type="int">227</pageWidth> <!-- size must be set in printer driver -->\n\t\t<pageHeight type="int">842</pageHeight> <!-- size must be set in printer driver -->\n\t\t<pageLayoutMode type="str">Standard</pageLayoutMode>\n\t\t<ignoreWarningOnSetPageLayout type="bool">True</ignoreWarningOnSetPageLayout>\n        <topMargin type="float">0.0</topMargin>\n        <bottomMargin type="float">0.0</bottomMargin>\n        <leftMargin type="float">0.0</leftMargin>\n        <rightMargin type="float">0.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\toh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name\nFROM order_header oh\nJOIN event ev ON oh.event_id= ev.event_id\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Order Id" type="int">oh.order_header_id</condition>\n\t\t\t<condition code="delivery_type" description="Delivery Type" type="str">oh.delivery</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>order_id</fieldName>\n\t\t<fieldName>order_number</fieldName>\n\t\t<fieldName>order_date</fieldName>\n\t\t<fieldName>order_time</fieldName>\n\t\t<fieldName>user</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n\t\t<fieldName>delivery</fieldName>\n\t\t<fieldName>table_number</fieldName>\n\t\t<fieldName>covers</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n        <band height="35.0">\n\t\t\t<special left="0.0" top="0.0" width="227.0" height="15.0" fontItalic="True" textAlign="AlignHCenter">companyDescription</special>\n\t\t\t<field left="0.0" top="15.0" width="227.0" height="15.0" fontWeight="Bold" fontItalic="True" textAlign="AlignHCenter">event_description</field>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n    </groups>\n    <details>\n\t\t<band height="125.0"  newPageAfter="True">\n\t\t\t<execute trigger="Before">\n# set order information\nband[0].value = f"Ordine: {record['order_number'] or ''} Data {record['order_date'].toString('dd/MM/yyyy')} Ore {record['order_time'].toString('hh:mm')}"\n\n# set cash desk and user\nband[2].value = f"Cassa: {record['cash_desk'] or ''} / {record['user'] or ''}"\n\n# set table number and customer name\nlst = []\nif record['table_number'] is not None: lst.append(record['table_number'])\nif record['customer_name'] is not None: lst.append(record['customer_name'])\nband[4].value = " / ".join(lst)\n\t\t\t</execute>\n           \t<label left="0.0" top="0.0" width="227.0" height="15.0" fontWeight="Bold" fontItalic="True" textAlign="AlignLeft">replaced text</label> <!-- order number -->\n\t\t\t<label left="0.0" top="20.0" width="227.0" height="15.0" fontWeight="Bold">Copia: coperti</label>\n\t\t\t<!-- covers header and detail -->\n\t\t\t<label left="0.0" top="40.0" width="227.0" height="20.0">replaced text</label> <!-- cash desk and user -->\n           \t<label left="0.0" top="60.0" width="50.0" height="20.0">Tavolo:</label>\n\t\t\t<label left="55.0" top="60.0" width="170.0" height="20.0">replaced text</label>\n\t\t\t<label left="0.0" top="80.0" width="50.0" height="20.0">Coperti:</label>\n\t\t\t<field left="55.0" top="80.0" width="145.0" height="20.0">covers</field>\n        </band>\n    </details>\n    <pageFooter>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.534+01	system	2026-12-07 21:05:05.534+01	system	0	39	D	order_list	en_US	ORDER_LIST	Order list report	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Order list report</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">10.0</topMargin>\n        <bottomMargin type="float">10.0</bottomMargin>\n        <leftMargin type="float">10.0</leftMargin>\n        <rightMargin type="float">10.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\toh.order_header_id,\n\toh.event_id,  \n    ev.description, \n\tev.start_date,\n\tev.end_date,\n    oh.order_number,\n    oh.order_date,\n    oh.order_time,\n    oh.stat_order_date,\n    oh.stat_order_day_part,\n    oh.cash_desk,\n    oh.delivery,\n    oh.table_num,\n    oh.customer_name,\n    oh.covers,\n    oh.total_amount - oh.discount,\n    oh.discount,\n    oh.cash,\n    oh.change,\n    oh.status,\n    oh.fulfillment_date,\n    ol.order_line_id,\n    ol.item_id,\n    it.description,\n    ol.variants,\n    ol.quantity,\n    ol.price,\n    ol.amount\nFROM order_header oh\nJOIN order_line ol ON oh.order_header_id = ol.order_header_id\nJOIN event ev ON oh.event_id = ev.event_id\nJOIN item it ON ol.item_id = it.item_id;\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="event" description="Event" type="int" reference="eventList">oh.event_id</condition>\n\t\t\t<condition code="event_description" description="Event description" type="str">ev.description</condition>\n\t\t\t<condition code="order_date" description="Order date" type="date">oh.order_date</condition>\n\t\t\t<condition code="order_number" description="Order number" type="int">oh.order_number</condition>\n\t\t\t<condition code="cash_desk" description="Cash desk" type="str">oh.cash_desk</condition>\n            <condition code="item" description="Item" type="int" reference="itemList">ol.item_id</condition>\n\t\t\t<condition code="total_amount" description="Total amount" type="decimal">(oh.total_amount - oh.discount)</condition>\n        </conditions>\n    </query>\n\t <parameters>\n        <parameter type="bool" id="printDetails" default="False">Print report details</parameter>\n    </parameters>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n        <fieldName>id</fieldName>\n        <fieldName>event_id</fieldName>\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>start_date</fieldName>\n\t\t<fieldName>end_date</fieldName>\n\t\t<fieldName>order_number</fieldName>\n\t\t<fieldName>order_date</fieldName>\n        <fieldName>order_time</fieldName>\n        <fieldName>stat_order_date</fieldName>\n\t\t<fieldName>stat_order_day_part</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n\t\t<fieldName>delivery</fieldName>\n\t\t<fieldName>table_num</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n\t\t<fieldName>covers</fieldName>\n\t\t<fieldName>total_amount</fieldName>\n\t\t<fieldName>discount</fieldName>\n\t\t<fieldName>cash</fieldName>\n\t\t<fieldName>change</fieldName>\n\t\t<fieldName>status</fieldName>\n\t\t<fieldName>fulfillment_date</fieldName>\n\t\t<fieldName>detail_id</fieldName>\n\t\t<fieldName>item</fieldName>\n\t\t<fieldName>item_description</fieldName>\n\t\t<fieldName>variants</fieldName>\n\t\t<fieldName>quantity</fieldName>\n\t\t<fieldName>price</fieldName>\n\t\t<fieldName>amount</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n       <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Company:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Date:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">ORDER LIST REPORT</label>\n\t\t</band>\n\t\t<band height="20">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Event:</label>\n\t\t\t<field left="50.0" top="0.0" width="270.0" height="20.0">event_description</field>\n\t\t\t<label left="290.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Start date:</label>\n\t\t\t<field left="350.0" top="0.0" width="80.0" height="20.0">start_date</field>\n\t\t\t<label left="440.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">End date:</label>\n\t\t\t<field left="490.0" top="0.0" width="80.0" height="20.0">end_date</field>\n\t\t</band>\n\t\t<band height="30" isVisibleParameter="Not printDetails">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="45.0" y1="0.0" x2="45.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="105.0" y1="0.0" x2="105.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="145.0" y1="0.0" x2="145.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="235.0" y1="0.0" x2="235.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="265.0" y1="0.0" x2="265.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="325.0" y1="0.0" x2="325.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="455.0" y1="0.0" x2="455.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="505.0" y1="0.0" x2="505.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n            <label left="0.0" top="3.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Number</label>\n\t\t\t<label left="50.0" top="3.0" width="50.0" height="15.0" fontWeight="Bold">Date</label>\n\t\t\t<label left="110.0" top="3.0" width="40.0" height="15.0" fontWeight="Bold">Time</label>\n\t\t\t<label left="150.0" top="3.0" width="80.0" height="15.0" fontWeight="Bold">Cash desk</label>\n\t\t\t<label left="230.0" top="3.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">T/A</label>\n\t\t\t<label left="270.0" top="3.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Table</label>\n\t\t\t<label left="330.0" top="3.0" width="120.0" height="15.0" fontWeight="Bold">Customer</label>\n\t\t\t<label left="450.0" top="3.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Covers</label>\n\t\t\t<label left="500.0" top="3.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Total</label>\n\t\t</band>\n\t\t<band height="45.0" isVisibleParameter="printDetails">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="45.0" y1="0.0" x2="45.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="105.0" y1="0.0" x2="105.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="145.0" y1="0.0" x2="145.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="235.0" y1="0.0" x2="235.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="265.0" y1="0.0" x2="265.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="325.0" y1="0.0" x2="325.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="455.0" y1="0.0" x2="455.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="505.0" y1="0.0" x2="505.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<rectangle left="50.0" top="15.0" width="500.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="390.0" y1="15.0" x2="390.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="450.0" y1="15.0" x2="450.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="500.0" y1="15.0" x2="500.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n            <label left="0.0" top="3.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Number</label>\n\t\t\t<label left="50.0" top="3.0" width="50.0" height="15.0" fontWeight="Bold">Date</label>\n\t\t\t<label left="110.0" top="3.0" width="40.0" height="15.0" fontWeight="Bold">Time</label>\n\t\t\t<label left="150.0" top="3.0" width="80.0" height="15.0" fontWeight="Bold">Cash desk</label>\n\t\t\t<label left="230.0" top="3.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">T/A</label>\n\t\t\t<label left="270.0" top="3.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Table</label>\n\t\t\t<label left="330.0" top="3.0" width="120.0" height="15.0" fontWeight="Bold">Customer</label>\n\t\t\t<label left="450.0" top="3.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Covers</label>\n\t\t\t<label left="500.0" top="3.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Total</label>\n\t\t\t<label left="60.0" top="18.0" width="330.0" height="15.0" fontWeight="Bold">Item</label>\n\t\t\t<label left="390.0" top="18.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Quantity</label>\n\t\t\t<label left="440.0" top="18.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Price</label>\n\t\t\t<label left="490.0" top="18.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Amount</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="event_description" reverse="False"><!-- event group -->\n            <groupHeader>\n            </groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="30.0" newPageAfter="True">\n\t\t\t\t<line x1="0.0" y1="5.0" x2="410.0" y2="5.0" lineWidth="0.5"/>\n\t\t\t\t<rectangle left="430.0" top="5.0" width="130.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t<line x1="432.0" y1="26.0" x2="561.0" y2="26.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t\t<line x1="561.0" y1="7.0" x2="561.0" y2="26.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t\t<label left="450.0" top="10.0" width="50.0" height="15.0" fontWeight="Bold">Total:</label>\n\t\t\t\t<summary function="sum" onRelatedField="id" left="480.0" top="10.0" width="70.0" height="15.0" textAlign="AlignRight" fontWeight="Bold" format="amount">total_amount</summary>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n\t\t<group field="id" reverse="False"><!-- event group -->\n            <groupHeader>\n\t\t\t\t<band height="17.0" canGrow="True" isVisible="True">\n\t\t\t\t\t<field left="0.0" top="0" width="30.0" height="15.0" textAlign="AlignRight">order_number</field>\n\t\t\t\t\t<field left="50.0" top="0" width="60.0" height="15.0" textAlign="AlignLeft">order_date</field>\n\t\t\t\t\t<field left="110.0" top="0" width="40.0" height="15.0" textAlign="AlignLeft">order_time</field>\n\t\t\t\t\t<field left="150.0" top="0" width="80.0" height="15.0" textAlign="AlignLeft">cash_desk</field>\n\t\t\t\t\t<field left="230.0" top="0" width="40.0" height="15.0" textAlign="AlignHCenter">delivery</field>\n\t\t\t\t\t<field left="270.0" top="0" width="50.0" height="15.0" textAlign="AlignRight">table_num</field>\n\t\t\t\t\t<field left="330.0" top="0" width="120.0" height="15.0" textAlign="AlignLeft" canGrow="True">customer_name</field>\n\t\t\t\t\t<field left="450.0" top="0" width="40.0" height="15.0" textAlign="AlignRight">covers</field>\n\t\t\t\t\t<field left="500.0" top="0" width="50.0" height="15.0" textAlign="AlignRight" format="amount">total_amount</field>\n       \t\t\t</band>\n            </groupHeader>\n\t\t\t<groupFooter>\n\t\t\t</groupFooter>\n        </group>\n    </groups>\n    <details>\n        <band height="17.0" canGrow="True" isVisibleParameter="printDetails">\n\t\t\t<execute trigger="Before">\nif record['variants']:\n\tband[0].value = record['item_description'] + ' ' + record['variants']\nelse:\n\tband[0].value = record['item_description']\n\t\t\t</execute>\n\t\t\t<label left="60.0" top="0.0" width="330.0" height="10.0" fontSize="7" canGrow="True">replaced text</label>\n\t\t\t<field left="390.0" top="0.0" width="40.0" height="10.0" fontSize="7" textAlign="AlignRight" format="quantity">quantity</field>\n\t\t\t<field left="440.0" top="0.0" width="50.0" height="10.0" fontSize="7" textAlign="AlignRight" format="price">price</field>\n\t\t\t<field left="490.0" top="0.0" width="50.0" height="10.0" fontSize="7" textAlign="AlignRight" format="amount">amount</field>\n\t\t</band>\n    </details>\n    <pageFooter>\n        <band height="35.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Page:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.539+01	system	2026-12-07 21:05:05.539+01	system	0	40	D	order_list	it_IT	ORDER_LIST	Stampa elenco ordini	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa lista ordini</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">10.0</topMargin>\n        <bottomMargin type="float">10.0</bottomMargin>\n        <leftMargin type="float">10.0</leftMargin>\n        <rightMargin type="float">10.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\toh.order_header_id,\n\toh.event_id,  \n    ev.description, \n\tev.start_date,\n\tev.end_date,\n    oh.order_number,\n    oh.order_date,\n    oh.order_time,\n    oh.stat_order_date,\n    oh.stat_order_day_part,\n    oh.cash_desk,\n    oh.delivery,\n    oh.table_num,\n    oh.customer_name,\n    oh.covers,\n    oh.total_amount - oh.discount,\n    oh.discount,\n    oh.cash,\n    oh.change,\n    oh.status,\n    oh.fulfillment_date,\n    ol.order_line_id,\n    ol.item_id,\n    it.description,\n    ol.variants,\n    ol.quantity,\n    ol.price,\n    ol.amount\nFROM order_header oh\nJOIN order_line ol ON oh.order_header_id = ol.order_header_id\nJOIN event ev ON oh.event_id = ev.event_id\nJOIN item it ON ol.item_id = it.item_id;\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="event" description="Evento" type="int" reference="eventList">oh.event_id</condition>\n\t\t\t<condition code="event_description" description="Descrizione evento" type="str">ev.description</condition>\n\t\t\t<condition code="order_date" description="Data ordine" type="date">oh.order_date</condition>\n\t\t\t<condition code="order_number" description="Numero ordine" type="int">oh.order_number</condition>\n\t\t\t<condition code="cash_desk" description="Cassa" type="str">oh.cash_desk</condition>\n            <condition code="item" description="Articolo" type="int" reference="itemList">ol.item_id</condition>\n\t\t\t<condition code="total_amount" description="Importo totale" type="decimal">(oh.total_amount - oh.discount)</condition>\n        </conditions>\n    </query>\n\t <parameters>\n        <parameter type="bool" id="printDetails" default="False">Stampa dettagli</parameter>\n    </parameters>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n        <fieldName>id</fieldName>\n        <fieldName>event_id</fieldName>\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>start_date</fieldName>\n\t\t<fieldName>end_date</fieldName>\n\t\t<fieldName>order_number</fieldName>\n\t\t<fieldName>order_date</fieldName>\n        <fieldName>order_time</fieldName>\n        <fieldName>stat_order_date</fieldName>\n\t\t<fieldName>stat_order_day_part</fieldName>\n\t\t<fieldName>cash_desk</fieldName>\n\t\t<fieldName>delivery</fieldName>\n\t\t<fieldName>table_num</fieldName>\n\t\t<fieldName>customer_name</fieldName>\n\t\t<fieldName>covers</fieldName>\n\t\t<fieldName>total_amount</fieldName>\n\t\t<fieldName>discount</fieldName>\n\t\t<fieldName>cash</fieldName>\n\t\t<fieldName>change</fieldName>\n\t\t<fieldName>status</fieldName>\n\t\t<fieldName>fulfillment_date</fieldName>\n\t\t<fieldName>detail_id</fieldName>\n\t\t<fieldName>item</fieldName>\n\t\t<fieldName>item_description</fieldName>\n\t\t<fieldName>variants</fieldName>\n\t\t<fieldName>quantity</fieldName>\n\t\t<fieldName>price</fieldName>\n\t\t<fieldName>amount</fieldName>\n    </columns>\n    <pageHeader>\n       <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Azienda:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Data:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">STAMPA LISTA ORDINI</label>\n\t\t</band>\n\t\t<band height="20">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Evento:</label>\n\t\t\t<field left="50.0" top="0.0" width="270.0" height="20.0">event_description</field>\n\t\t\t<label left="290.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Data inizio:</label>\n\t\t\t<field left="350.0" top="0.0" width="80.0" height="20.0">start_date</field>\n\t\t\t<label left="440.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Data fine:</label>\n\t\t\t<field left="490.0" top="0.0" width="80.0" height="20.0">end_date</field>\n\t\t</band>\n\t\t<band height="30" isVisibleParameter="Not printDetails">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="45.0" y1="0.0" x2="45.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="105.0" y1="0.0" x2="105.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="145.0" y1="0.0" x2="145.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="235.0" y1="0.0" x2="235.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="265.0" y1="0.0" x2="265.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="325.0" y1="0.0" x2="325.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="455.0" y1="0.0" x2="455.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="505.0" y1="0.0" x2="505.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n         \t<label left="0.0" top="3.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Numero</label>\n\t\t\t<label left="50.0" top="3.0" width="50.0" height="15.0" fontWeight="Bold">Data</label>\n\t\t\t<label left="110.0" top="3.0" width="40.0" height="15.0" fontWeight="Bold">Ora</label>\n\t\t\t<label left="150.0" top="3.0" width="80.0" height="15.0" fontWeight="Bold">Cassa</label>\n\t\t\t<label left="230.0" top="3.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">T/A</label>\n\t\t\t<label left="270.0" top="3.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Tavolo</label>\n\t\t\t<label left="330.0" top="3.0" width="120.0" height="15.0" fontWeight="Bold">Cliente</label>\n\t\t\t<label left="450.0" top="3.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Coperti</label>\n\t\t\t<label left="500.0" top="3.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Totale</label>\n\t\t</band>\n\t\t<band height="45.0" isVisibleParameter="printDetails">\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="45.0" y1="0.0" x2="45.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="105.0" y1="0.0" x2="105.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="145.0" y1="0.0" x2="145.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="235.0" y1="0.0" x2="235.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="265.0" y1="0.0" x2="265.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="325.0" y1="0.0" x2="325.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="455.0" y1="0.0" x2="455.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="505.0" y1="0.0" x2="505.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<rectangle left="50.0" top="15.0" width="500.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="390.0" y1="15.0" x2="390.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="450.0" y1="15.0" x2="450.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="500.0" y1="15.0" x2="500.0" y2="30.0" lineWidth="0.5" style="SolidLine"/>\n         \t<label left="0.0" top="3.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Numero</label>\n\t\t\t<label left="50.0" top="3.0" width="50.0" height="15.0" fontWeight="Bold">Data</label>\n\t\t\t<label left="110.0" top="3.0" width="40.0" height="15.0" fontWeight="Bold">Ora</label>\n\t\t\t<label left="150.0" top="3.0" width="80.0" height="15.0" fontWeight="Bold">Cassa</label>\n\t\t\t<label left="230.0" top="3.0" width="40.0" height="15.0" fontWeight="Bold" textAlign="AlignHCenter">T/A</label>\n\t\t\t<label left="270.0" top="3.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Tavolo</label>\n\t\t\t<label left="330.0" top="3.0" width="120.0" height="15.0" fontWeight="Bold">Cliente</label>\n\t\t\t<label left="450.0" top="3.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Coperti</label>\n\t\t\t<label left="500.0" top="3.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Totale</label>\n\t\t\t<label left="60.0" top="18.0" width="330.0" height="15.0" fontWeight="Bold">Articolo</label>\n\t\t\t<label left="390.0" top="18.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Quantità</label>\n\t\t\t<label left="440.0" top="18.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Prezzo</label>\n\t\t\t<label left="490.0" top="18.0" width="50.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Importo</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="event_description" reverse="False"><!-- event group -->\n            <groupHeader>\n            </groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="30.0" newPageAfter="True">\n\t\t\t\t\t<line x1="0.0" y1="5.0" x2="410.0" y2="5.0" lineWidth="0.5"/>\n\t\t\t\t\t<rectangle left="430.0" top="5.0" width="130.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<line x1="432.0" y1="26.0" x2="561.0" y2="26.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t\t\t<line x1="561.0" y1="7.0" x2="561.0" y2="26.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t\t\t<label left="450.0" top="10.0" width="50.0" height="15.0" fontWeight="Bold">Totale:</label>\n\t\t\t\t<summary function="sum" onRelatedField="id" left="480.0" top="10.0" width="70.0" height="15.0" textAlign="AlignRight" fontWeight="Bold" format="amount">total_amount</summary>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n\t\t<group field="id" reverse="False"><!-- event group -->\n            <groupHeader>\n\t\t\t\t<band height="17.0" canGrow="True" isVisible="True">\n\t\t\t\t\t<field left="0.0" top="0" width="30.0" height="15.0" textAlign="AlignRight">order_number</field>\n\t\t\t\t\t<field left="50.0" top="0" width="60.0" height="15.0" textAlign="AlignLeft">order_date</field>\n\t\t\t\t\t<field left="110.0" top="0" width="40.0" height="15.0" textAlign="AlignLeft">order_time</field>\n\t\t\t\t\t<field left="150.0" top="0" width="80.0" height="15.0" textAlign="AlignLeft">cash_desk</field>\n\t\t\t\t\t<field left="230.0" top="0" width="40.0" height="15.0" textAlign="AlignHCenter">delivery</field>\n\t\t\t\t\t<field left="270.0" top="0" width="50.0" height="15.0" textAlign="AlignRight">table_num</field>\n\t\t\t\t\t<field left="330.0" top="0" width="120.0" height="15.0" textAlign="AlignLeft" canGrow="True">customer_name</field>\n\t\t\t\t\t<field left="450.0" top="0" width="40.0" height="15.0" textAlign="AlignRight">covers</field>\n\t\t\t\t\t<field left="500.0" top="0" width="50.0" height="15.0" textAlign="AlignRight" format="amount">total_amount</field>\n       \t\t\t</band>\n            </groupHeader>\n\t\t\t<groupFooter>\n\t\t\t</groupFooter>\n        </group>\n    </groups>\n    <details>\n        <band height="17.0" canGrow="True" isVisibleParameter="printDetails">\n\t\t\t<execute trigger="Before">\nif record['variants']:\n\tband[0].value = record['item_description'] + ' ' + record['variants']\nelse:\n\tband[0].value = record['item_description']\n\t\t\t</execute>\n\t\t\t<label left="60.0" top="0.0" width="330.0" height="10.0" fontSize="7" canGrow="True">replaced text</label>\n\t\t\t<field left="390.0" top="0.0" width="40.0" height="10.0" fontSize="7" textAlign="AlignRight" format="quantity">quantity</field>\n\t\t\t<field left="440.0" top="0.0" width="50.0" height="10.0" fontSize="7" textAlign="AlignRight" format="price">price</field>\n\t\t\t<field left="490.0" top="0.0" width="50.0" height="10.0" fontSize="7" textAlign="AlignRight" format="amount">amount</field>\n\t\t</band>\n    </details>\n    <pageFooter>\n        <band height="35.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Pagina:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.542+01	system	2026-12-07 21:05:05.542+01	system	0	41	D	inventory	en_US	INVENTORY	Inventory report	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Inventory</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">10.0</topMargin>\n        <bottomMargin type="float">10.0</bottomMargin>\n        <leftMargin type="float">10.0</leftMargin>\n        <rightMargin type="float">10.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tiv.event_id \t\t\t\tAS event, \n\tev.description \t\t\t\tAS event_description,\n\tev.start_date\t\t\t\tAS start_date,\n\tev.end_date\t\t\t\t\tAS end_date,\n    dp.department_id\t\t\tAS department,\n    dp.description \t\t\t\tAS department_description,\n    iv.item_id \t\t\t\t\tAS item,\n    it.description \t\t\t\tAS item_description,\n\tit.has_inventory_control \tAS inventory_control,\n\tit.has_delivered_control \tAS delivered_control,\n\tiv.loaded\t\t\t\t\tAS loaded,\n    iv.unloaded \t\t\t\tAS unloaded,\n\tiv.stock\t\t\t\t\tAS stock,\n\tiv.ordered\t\t\t\t\tAS ordered,\n\tiv.available\t\t\t\tAS available\nFROM inventory iv\nJOIN event ev ON iv.event_id = ev.event_id\nJOIN item it ON iv.item_id = it.item_id\nJOIN department dp ON it.department_id = dp.department_id\n        </select>\n\t\t<where>iv.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n\t\t\t<condition code="event" description="Event" type="int" reference="eventList">iv.event_id</condition>\n         \t<condition code="event_description" description="Event description" type="str">ev.description</condition>\n\t\t\t<condition code="department" description="Department" type="int">dp.department_id</condition>\n\t\t\t<condition code="department_description" description="Department description" type="str">dp.description</condition>\n\t\t\t<condition code="item" description="Item" type="int">iv.item_id</condition>\n\t\t\t<condition code="item_description" description="Item description" type="str">it.description</condition>\n\t\t\t<condition code="inventory_control" description="Inventory control" type="bool">it.has_inventory_control</condition>\n\t\t\t<condition code="delivered_control" description="Delivered control" type="bool">it.has_delivered_control</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n        <fieldName>event</fieldName>\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>start_date</fieldName>\n\t\t<fieldName>end_date</fieldName>\n        <fieldName>department</fieldName>\n\t\t<fieldName>department_description</fieldName>\n\t\t<fieldName>item</fieldName>\n\t\t<fieldName>item_description</fieldName>\n\t\t<fieldName>inventory_control</fieldName>\n\t\t<fieldName>delivered_control</fieldName>\n\t\t<fieldName>loaded</fieldName>\n\t\t<fieldName>unloaded</fieldName>\n\t\t<fieldName>stock</fieldName>\n\t\t<fieldName>ordered</fieldName>\n\t\t<fieldName>available</fieldName>\n    </columns>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Company:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Date:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">INVENTORY</label>\n\t\t</band>\n\t\t<band height= "45">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Event:</label>\n\t\t\t<field left="50.0" top="0.0" width="270.0" height="20.0">event_description</field>\n\t\t\t<label left="290.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Start date:</label>\n\t\t\t<field left="350.0" top="0.0" width="80.0" height="20.0">start_date</field>\n\t\t\t<label left="440.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">End date:</label>\n\t\t\t<field left="490.0" top="0.0" width="80.0" height="20.0">end_date</field>\n\t\t\t<rectangle left="0.0" top="25.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="100.0" y1="25.0" x2="100.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="255.0" y1="25.0" x2="255.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="325.0" y1="25.0" x2="325.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="385.0" y1="25.0" x2="385.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="445.0" y1="25.0" x2="445.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="505.0" y1="25.0" x2="505.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="5.0" top="27.0" width="100.0" height="20.0" fontWeight="Bold">Department</label>\n\t\t\t<label left="105.0" top="27.0" width="155.0" height="20.0" fontWeight="Bold">Item</label>\n\t\t\t<label left="260.0" top="27.0" width="55.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Loaded</label>\n\t\t\t<label left="320.0" top="27.0" width="55.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Unloaded</label>\n\t\t\t<label left="380.0" top="27.0" width="55.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Stock</label>\n\t\t\t<label left="440.0" top="27.0" width="55.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Ordered</label>\n\t\t\t<label left="500.0" top="27.0" width="55.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Available</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n\t\t<!-- groups are nested -->\n        <group field="event_description" reverse="False">\n\t\t\t<groupFooter>\n\t\t\t\t<band newPageAfter="True"></band>\t\t\t\n\t\t\t</groupFooter>\n\t\t</group>\n\t\t<group field="department_description" reverse="False">\n\t\t</group>\n    </groups>\n    <details>\n        <band height="15.0" canGrow="True" isVisible="True">\n\t\t\t<field left="5.0" top="0" width="90.0" height="20.0" textAlign="AlignLeft" suppressRepeated="True">department_description</field>\n\t\t\t<field left="105.0" top="0" width="100.0" height="20.0" textAlign="AlignLeft">item_description</field>\n\t\t\t<field left="260.0" top="0" width="55.0" height="20.0" textAlign="AlignRight" format="quantity">loaded</field>\n\t\t\t<field left="320.0" top="0" width="55.0" height="20.0" textAlign="AlignRight" format="quantity">unloaded</field>\n\t\t\t<field left="380.0" top="0" width="55.0" height="20.0" textAlign="AlignRight" format="quantity">stock</field>\n\t\t\t<field left="440.0" top="0" width="55.0" height="20.0" textAlign="AlignRight" format="quantity">ordered</field>\n\t\t\t<field left="500.0" top="0" width="55.0" height="20.0" textAlign="AlignRight" format="quantity">available</field>\n        </band>\n    </details>\n    <pageFooter>\n        <band height="35.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Page:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.545+01	system	2026-12-07 21:05:05.545+01	system	0	42	D	inventory	it_IT	INVENTORY	Stampa inventario	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa inventario</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">10.0</topMargin>\n        <bottomMargin type="float">10.0</bottomMargin>\n        <leftMargin type="float">10.0</leftMargin>\n        <rightMargin type="float">10.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tiv.event_id \t\t\t\tAS event, \n\tev.description \t\t\t\tAS event_description,\n\tev.start_date\t\t\t\tAS start_date,\n\tev.end_date\t\t\t\t\tAS end_date,\n    dp.department_id\t\t\tAS department,\n    dp.description \t\t\t\tAS department_description,\n    iv.item_id \t\t\t\t\tAS item,\n    it.description \t\t\t\tAS item_description,\n\tit.has_inventory_control \tAS inventory_control,\n\tit.has_delivered_control \tAS delivered_control,\n\tiv.loaded\t\t\t\t\tAS loaded,\n    iv.unloaded \t\t\t\tAS unloaded,\n\tiv.stock\t\t\t\t\tAS stock,\n\tiv.ordered\t\t\t\t\tAS ordered,\n\tiv.available\t\t\t\tAS available\nFROM inventory iv\nJOIN event ev ON iv.event_id = ev.event_id\nJOIN item it ON iv.item_id = it.item_id\nJOIN department dp ON it.department_id = dp.department_id\n        </select>\n\t\t<where>iv.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n\t\t\t<condition code="event" description="Evento" type="int" reference="eventList">iv.event_id</condition>\n         \t<condition code="event_description" description="Descrizione evento" type="str">ev.description</condition>\n\t\t\t<condition code="department" description="Reparto" type="int">dp.department_id</condition>\n\t\t\t<condition code="department_description" description="Descrizione reparto" type="str">dp.description</condition>\n\t\t\t<condition code="item" description="Articolo" type="int">iv.item_id</condition>\n\t\t\t<condition code="item_description" description="Descrizione articolo" type="str">it.description</condition>\n\t\t\t<condition code="inventory_control" description="Controllo esistenza" type="bool">it.has_inventory_control</condition>\n\t\t\t<condition code="delivered_control" description="Controllo consegnato" type="bool">it.has_delivered_control</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n        <fieldName>event</fieldName>\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>start_date</fieldName>\n\t\t<fieldName>end_date</fieldName>\n        <fieldName>department</fieldName>\n\t\t<fieldName>department_description</fieldName>\n\t\t<fieldName>item</fieldName>\n\t\t<fieldName>item_description</fieldName>\n\t\t<fieldName>inventory_control</fieldName>\n\t\t<fieldName>delivered_control</fieldName>\n\t\t<fieldName>loaded</fieldName>\n\t\t<fieldName>unloaded</fieldName>\n\t\t<fieldName>stock</fieldName>\n\t\t<fieldName>ordered</fieldName>\n\t\t<fieldName>available</fieldName>\n    </columns>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Azienda:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Data:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">INVENTARIO</label>\n\t\t</band>\n\t\t<band height= "45">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Evento:</label>\n\t\t\t<field left="50.0" top="0.0" width="270.0" height="20.0">event_description</field>\n\t\t\t<label left="290.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Data inizio:</label>\n\t\t\t<field left="350.0" top="0.0" width="80.0" height="20.0">start_date</field>\n\t\t\t<label left="440.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Data fine:</label>\n\t\t\t<field left="490.0" top="0.0" width="80.0" height="20.0">end_date</field>\n\t\t\t<rectangle left="0.0" top="25.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="100.0" y1="25.0" x2="100.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="255.0" y1="25.0" x2="255.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="325.0" y1="25.0" x2="325.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="385.0" y1="25.0" x2="385.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="445.0" y1="25.0" x2="445.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="505.0" y1="25.0" x2="505.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="5.0" top="27.0" width="100.0" height="20.0" fontWeight="Bold">Reparto</label>\n\t\t\t<label left="105.0" top="27.0" width="155.0" height="20.0" fontWeight="Bold">Articolo</label>\n\t\t\t<label left="260.0" top="27.0" width="55.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Carico</label>\n\t\t\t<label left="320.0" top="27.0" width="55.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Scarico</label>\n\t\t\t<label left="380.0" top="27.0" width="55.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Esistenza</label>\n\t\t\t<label left="440.0" top="27.0" width="55.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Ordinati</label>\n\t\t\t<label left="500.0" top="27.0" width="55.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Disponibili</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n\t\t<!-- groups are nested -->\n        <group field="event_description" reverse="False">\n\t\t\t<groupFooter>\n\t\t\t\t<band newPageAfter="True"></band>\t\t\t\n\t\t\t</groupFooter>\n\t\t</group>\n\t\t<group field="department_description" reverse="False">\n\t\t</group>\n    </groups>\n    <details>\n        <band height="15.0" canGrow="True" isVisible="True">\n\t\t\t<field left="5.0" top="0" width="90.0" height="20.0" textAlign="AlignLeft" suppressRepeated="True">department_description</field>\n\t\t\t<field left="105.0" top="0" width="100.0" height="20.0" textAlign="AlignLeft">item_description</field>\n\t\t\t<field left="260.0" top="0" width="55.0" height="20.0" textAlign="AlignRight" format="quantity">loaded</field>\n\t\t\t<field left="320.0" top="0" width="55.0" height="20.0" textAlign="AlignRight" format="quantity">unloaded</field>\n\t\t\t<field left="380.0" top="0" width="55.0" height="20.0" textAlign="AlignRight" format="quantity">stock</field>\n\t\t\t<field left="440.0" top="0" width="55.0" height="20.0" textAlign="AlignRight" format="quantity">ordered</field>\n\t\t\t<field left="500.0" top="0" width="55.0" height="20.0" textAlign="AlignRight" format="quantity">available</field>\n        </band>\n    </details>\n    <pageFooter>\n        <band height="35.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Pagina:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.548+01	system	2026-12-07 21:05:05.548+01	system	0	43	D	ordered_delivered_A5	en_US	ORDERED_DELIVERED	Ordered delivered (A5)	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Ordered delivered report</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A5</pageSize>\n        <topMargin type="float">10.0</topMargin>\n        <bottomMargin type="float">10.0</bottomMargin>\n        <leftMargin type="float">10.0</leftMargin>\n        <rightMargin type="float">10.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tod.event_id,\n\tev.description,\n    od.event_date,\n    od.day_part,\n    od.item_id,\n    it.description,\n\tod.ordered,\n    od.delivered\nFROM ordered_delivered od\nJOIN event ev ON od.event_id = ev.event_id\nJOIN item it ON od.item_id = it.item_id AND it.has_delivered_control IS true\n        </select>\n\t\t<where>od.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="event" description="Event" type="int">od.event_id</condition>\n\t\t\t<condition code="event_date" description="Event day" type="date">od.event_date</condition>\n\t\t\t<condition code="day_part" description="Day part" type="str">od.day_part</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n\t\t<fieldName>event</fieldName>\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>event_date</fieldName>\n\t\t<fieldName>day_part</fieldName>\n        <fieldName>item</fieldName>\n        <fieldName>item_description</fieldName>\n        <fieldName>ordered</fieldName>\n\t\t<fieldName>delivered</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n\t\t<band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Company:</label>\n\t\t\t<special left="50.0" top="0.0" width="290.0" height="15.0">companyDescription</special>\n\t\t\t<label left="325.0" top="0.0" width="25.0" height="15.0">Date:</label>\n\t\t\t<special left="350.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="385.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="386.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="386.0" y1="18.0" x2="386.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="385.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">ORDERED DELIVERED REPORT</label>\n\t\t</band>\n\t\t<band height="20">\n\t\t\t<execute trigger="Before">\nif record['day_part'] == 'L':\n\tband[3].value = 'Lunch'\nelse:\n\tband[3].value = 'Dinner'\n\t\t\t</execute>\n\t\t\t<label left="10.0" top="0.0" width="30.0" height="20.0" fontWeight="Bold">Date:</label>\n\t\t\t<field left="40.0" top="0.0" width="80.0" height="20.0">event_date</field>\n\t\t\t<label left="130.0" top="0.0" width="70.0" height="20.0" fontWeight="Bold">Lunch / Dinner:</label>\n\t\t\t<label left="200.0" top="0.0" width="60.0" height="20.0" textAlign="AlignLeft">replaced text</label><!-- day part description -->\n\t\t</band>\n\t\t<band height="20.0">\n\t\t\t<rectangle left="0.0" top="0.0" width="385.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="215.0" y1="0.0" x2="215.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="300.0" y1="0.0" x2="300.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n           \t<label left="10.0" top="2.0" width="200.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Item</label>\n           \t<label left="215.0" top="2.0" width="70.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Ordered</label>\n\t\t\t<label left="300.0" top="2.0" width="70.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Delivered</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="event" reverse="False">\n\t\t</group>\n\t\t<group field="event_date" reverse="False">\n\t\t</group>\n\t\t<group field="day_part" reverse="True">\n\t\t\t<groupFooter>\n\t\t\t\t<band newPageAfter="True" restartPageNumber="True"></band><!-- new page on change group -->\n\t\t\t</groupFooter>\n\t\t</group>\n\t\t<group field="item_description" reverse="False"><!-- only for sorting -->\n\t\t</group>\n    </groups>\n    <details>\n       <band height="15.0" canGrow="True" isVisible="True">\n\t\t\t<field left="10.0" top="2" width="320.0" height="12.0" canGrow="True">item_description</field>\n\t\t\t<field left="215.0" top="2" width="70.0" height="12.0" format="quantity" textAlign="AlignRight">ordered</field>\n\t\t\t<field left="300.0" top="2" width="70.0" height="12.0" format="quantity" textAlign="AlignRight">delivered</field>\n        </band>\n    </details>\n\t<pageFooter>\n        <band height="35.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="1.0" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.5" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="225.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="170.0" top="3.0" width="30.0" height="17.0">Page:</label>\n\t\t\t<special left="200.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="320.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="323.0" y1="18.0" x2="386.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="386.0" y1="3.0" x2="386.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="320.0" top="1.0" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="319.5" top="0.5" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="320.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.55+01	system	2026-12-07 21:05:05.55+01	system	0	44	D	ordered_delivered_A5	it_IT	ORDERED_DELIVERED	Stampa ordinato consegnato (A5)	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Stampa ordinato consegnato</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A5</pageSize>\n        <topMargin type="float">10.0</topMargin>\n        <bottomMargin type="float">10.0</bottomMargin>\n        <leftMargin type="float">10.0</leftMargin>\n        <rightMargin type="float">10.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tod.event_id,\n\tev.description,\n    od.event_date,\n    od.day_part,\n    od.item_id,\n    it.description,\n\tod.ordered,\n    od.delivered\nFROM ordered_delivered od\nJOIN event ev ON od.event_id = ev.event_id\nJOIN item it ON od.item_id = it.item_id AND it.has_delivered_control IS true\n        </select>\n\t\t<where>od.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="event" description="Evento" type="int">od.event_id</condition>\n\t\t\t<condition code="event_date" description="Data" type="date">od.event_date</condition>\n\t\t\t<condition code="day_part" description="Pranzo/Cena" type="str">od.day_part</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n\t\t<fieldName>event</fieldName>\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>event_date</fieldName>\n\t\t<fieldName>day_part</fieldName>\n        <fieldName>item</fieldName>\n        <fieldName>item_description</fieldName>\n        <fieldName>ordered</fieldName>\n\t\t<fieldName>delivered</fieldName>\n    </columns>\n    <parameters>\n    </parameters>\n    <pageHeader>\n\t\t<band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Azienda:</label>\n\t\t\t<special left="50.0" top="0.0" width="290.0" height="15.0">companyDescription</special>\n\t\t\t<label left="325.0" top="0.0" width="25.0" height="15.0">Data:</label>\n\t\t\t<special left="350.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="385.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="386.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="386.0" y1="18.0" x2="386.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="385.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">STAMPA ORDINATO CONSEGNATO</label>\n\t\t</band>\n\t\t<band height="20">\n\t\t\t<execute trigger="Before">\nif record['day_part'] == 'L':\n\tband[3].value = 'Pranzo'\nelse:\n\tband[3].value = 'Cena'\n\t\t\t</execute>\n\t\t\t<label left="10.0" top="0.0" width="30.0" height="20.0" fontWeight="Bold">Data:</label>\n\t\t\t<field left="40.0" top="0.0" width="80.0" height="20.0">event_date</field>\n\t\t\t<label left="130.0" top="0.0" width="70.0" height="20.0" fontWeight="Bold">Pranzo / Cena:</label>\n\t\t\t<label left="200.0" top="0.0" width="60.0" height="20.0" textAlign="AlignLeft">replaced text</label><!-- day part description -->\n\t\t</band>\n\t\t<band height="20.0">\n\t\t\t<rectangle left="0.0" top="0.0" width="385.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="215.0" y1="0.0" x2="215.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="300.0" y1="0.0" x2="300.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n           \t<label left="10.0" top="2.0" width="200.0" height="20.0" fontWeight="Bold" textAlign="AlignLeft">Articolo</label>\n           \t<label left="215.0" top="2.0" width="70.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Ordinato</label>\n\t\t\t<label left="300.0" top="2.0" width="70.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Consegnato</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="event" reverse="False">\n\t\t</group>\n\t\t<group field="event_date" reverse="False">\n\t\t</group>\n\t\t<group field="day_part" reverse="True">\n\t\t\t<groupFooter>\n\t\t\t\t<band newPageAfter="True" restartPageNumber="True"></band><!-- new page on change group -->\n\t\t\t</groupFooter>\n\t\t</group>\n\t\t<group field="item_description" reverse="False"><!-- only for sorting -->\n\t\t</group>\n    </groups>\n    <details>\n       <band height="15.0" canGrow="True" isVisible="True">\n\t\t\t<field left="10.0" top="2" width="320.0" height="12.0" canGrow="True">item_description</field>\n\t\t\t<field left="215.0" top="2" width="70.0" height="12.0" format="quantity" textAlign="AlignRight">ordered</field>\n\t\t\t<field left="300.0" top="2" width="70.0" height="12.0" format="quantity" textAlign="AlignRight">delivered</field>\n        </band>\n    </details>\n\t<pageFooter>\n        <band height="35.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="1.0" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.5" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="225.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="170.0" top="3.0" width="30.0" height="17.0">Pagina:</label>\n\t\t\t<special left="200.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="320.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="323.0" y1="18.0" x2="386.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="386.0" y1="3.0" x2="386.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="320.0" top="1.0" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="319.5" top="0.5" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="320.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.552+01	system	2026-12-07 21:05:05.552+01	system	0	45	D	sales_summary	en_US	SALES_SUMMARY	Sales summary	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Sales summary</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">10.0</topMargin>\n        <bottomMargin type="float">10.0</bottomMargin>\n        <leftMargin type="float">10.0</leftMargin>\n        <rightMargin type="float">10.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tevent_id,\n    event_description,\n\tstart_date,\n\tend_date,\n    order_date,\n\tnum_orders_lunch,\n\tnum_orders_dinner,\n    num_orders_lunch + num_orders_dinner AS num_orders,\n\tnum_covers_lunch,\n\tnum_covers_dinner,\n    num_covers_lunch + num_covers_dinner AS num_covers,\n\ttake_away_lunch,\n\ttake_away_dinner,\n    take_away_lunch + take_away_dinner AS take_away,\n\ttable_lunch,\n\ttable_dinner,\n    table_lunch + table_dinner AS table,\n\tamount_lunch,\n\tamount_dinner,\n    amount_lunch + amount_dinner AS amount,\n\tdiscount_lunch,\n\tdiscount_dinner,\n    discount_lunch + discount_dinner AS discount,\n\telectronic_lunch,\n\telectronic_dinner,\n\telectronic_lunch + electronic_dinner AS electronic,\n\tcash_lunch,\n\tcash_dinner,\n\tcash_lunch + cash_dinner AS cash,\n\ttotal_lunch AS total_lunch,\n\ttotal_dinner AS total_dinner,\n    total_lunch + total_dinner AS total\nFROM company.vw_sales_summary\n        </select>\n\t\t<where>company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="event" description="Event" type="int">event_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n        <fieldName>event</fieldName>\n        <fieldName>event_description</fieldName>\n\t\t<fieldName>start_date</fieldName>\n\t\t<fieldName>end_date</fieldName>\n\t\t<fieldName>order_date</fieldName>\n\t\t<fieldName>num_orders_lunch</fieldName>\n\t\t<fieldName>num_orders_dinner</fieldName>\n\t\t<fieldName>num_orders</fieldName>\n\t\t<fieldName>num_covers_lunch</fieldName>\n\t\t<fieldName>num_covers_dinner</fieldName>\n\t\t<fieldName>num_covers</fieldName>\n\t\t<fieldName>take_away_lunch</fieldName>\n\t\t<fieldName>take_away_dinner</fieldName>\n\t\t<fieldName>take_away</fieldName>\n\t\t<fieldName>table_lunch</fieldName>\n\t\t<fieldName>table_dinner</fieldName>\n\t\t<fieldName>table</fieldName>\n\t\t<fieldName>amount_lunch</fieldName>\n\t\t<fieldName>amount_dinner</fieldName>\n\t\t<fieldName>amount</fieldName>\n\t\t<fieldName>discount_lunch</fieldName>\n\t\t<fieldName>discount_dinner</fieldName>\n\t\t<fieldName>discount</fieldName>\n\t\t<fieldName>electronic_lunch</fieldName>\n\t\t<fieldName>electronic_dinner</fieldName>\n\t\t<fieldName>electronic</fieldName>\n\t\t<fieldName>cash_lunch</fieldName>\n\t\t<fieldName>cash_dinner</fieldName>\n\t\t<fieldName>cash</fieldName>\n\t\t<fieldName>total_lunch</fieldName>\n\t\t<fieldName>total_dinner</fieldName>\n\t\t<fieldName>total</fieldName>\n    </columns>\n    <parameters>\n\t\t<parameter type="bool" id="printDetails" default="False">Print daily details</parameter>\n    </parameters>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Company:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Date:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">SALES SUMMARY</label>\n\t\t</band>\n\t\t<band height="50">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Event:</label>\n\t\t\t<field left="50.0" top="0.0" width="270.0" height="20.0">event_description</field>\n\t\t\t<label left="290.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Start date:</label>\n\t\t\t<field left="350.0" top="0.0" width="80.0" height="20.0">start_date</field>\n\t\t\t<label left="440.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">End date:</label>\n\t\t\t<field left="490.0" top="0.0" width="80.0" height="20.0">end_date</field>\n\t\t\t<rectangle left="0.0" top="25.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="45.0" y1="25.0" x2="45.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="85.0" y1="25.0" x2="85.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="125.0" y1="25.0" x2="125.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="185.0" y1="25.0" x2="185.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="245.0" y1="25.0" x2="245.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="305.0" y1="25.0" x2="305.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="365.0" y1="25.0" x2="365.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="425.0" y1="25.0" x2="425.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="485.0" y1="25.0" x2="485.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="3.0" top="27.0" width="37.0" height="20.0" fontWeight="Bold">Date</label>\n\t\t\t<label left="40.0" top="27.0" width="40.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Orders</label>\n\t\t\t<label left="80.0" top="27.0" width="40.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Covers</label>\n\t\t\t<label left="120.0" top="27.0" width="60.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Take away</label>\n\t\t\t<label left="180.0" top="27.0" width="60.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Table</label>\n\t\t\t<label left="240.0" top="27.0" width="60.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Amount</label>\n\t\t\t<label left="300.0" top="27.0" width="60.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Discount</label>\n\t\t\t<label left="360.0" top="27.0" width="60.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Electronic</label>\n\t\t\t<label left="420.0" top="27.0" width="60.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Cash</label>\n\t\t\t<label left="480.0" top="27.0" width="70.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Total</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="event" reverse="False"><!-- event group -->\n            <groupHeader>\n            </groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="30.0" newPageAfter="True">\n\t\t\t\t\t<rectangle left="490.0" top="0.0" width="70.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<line x1="492.0" y1="21.0" x2="561.0" y2="21.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t\t\t<line x1="561.0" y1="2.0" x2="561.0" y2="22.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t\t\t<line x1="0.0" y1="0.0" x2="485.0" y2="0.0" lineWidth="0.5"/>\n\t\t\t\t\t<label left="0.0" top="5.0" width="50.0" height="20.0" fontWeight="Bold">Totals:</label>\n\t\t\t\t\t<summary function="sum" left="40.0" top="5.0" width="40.0" height="20.0" textAlign="AlignRight" fontWeight="Bold">num_orders</summary>\n\t\t\t\t\t<summary function="sum" left="80.0" top="5.0" width="40.0" height="20.0" textAlign="AlignRight" fontWeight="Bold">num_covers</summary>\n\t\t\t\t\t<summary function="sum" left="120.0" top="5.0" width="60.0" height="20.0" textAlign="AlignRight" fontWeight="Bold" format="amount">take_away</summary>\n\t\t\t\t\t<summary function="sum" left="180.0" top="5.0" width="60.0" height="20.0" textAlign="AlignRight" fontWeight="Bold" format="amount">table</summary>\n\t\t\t\t\t<summary function="sum" left="240.0" top="5.0" width="60.0" height="20.0" textAlign="AlignRight" fontWeight="Bold" format="amount">amount</summary>\n\t\t\t\t\t<summary function="sum" left="300.0" top="5.0" width="60.0" height="20.0" textAlign="AlignRight" fontWeight="Bold" format="amount">discount</summary>\n\t\t\t\t\t<summary function="sum" left="360.0" top="5.0" width="60.0" height="20.0" textAlign="AlignRight" fontWeight="Bold" format="amount">electronic</summary>\n\t\t\t\t\t<summary function="sum" left="420.0" top="5.0" width="60.0" height="20.0" textAlign="AlignRight" fontWeight="Bold" format="amount">cash</summary>\n\t\t\t\t\t<summary function="sum" left="480.0" top="5.0" width="70.0" height="20.0" textAlign="AlignRight" fontWeight="Bold" format="currency">total</summary>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n    </groups>\n    <details>\n        <band height="14.0" canGrow="True" isVisible="True">\n\t\t\t<field left="3.0" top="2" width="37.0" height="15.0" textAlign="AlignLeft">order_date</field>\n\t\t\t<field left="40.0" top="2" width="40.0" height="15.0" textAlign="AlignRight">num_orders</field>\n\t\t\t<field left="80.0" top="2" width="40.0" height="15.0" textAlign="AlignRight">num_covers</field>\n\t\t\t<field left="120.0" top="2" width="60.0" height="15.0" textAlign="AlignRight" format="amount">take_away</field>\n\t\t\t<field left="180.0" top="2" width="60.0" height="15.0" textAlign="AlignRight" format="amount">table</field>\n\t\t\t<field left="240.0" top="2" width="60.0" height="15.0" textAlign="AlignRight" format="amount">amount</field>\n\t\t\t<field left="300.0" top="2" width="60.0" height="15.0" textAlign="AlignRight" format="amount">discount</field>\n\t\t\t<field left="360.0" top="2" width="60.0" height="15.0" textAlign="AlignRight" format="amount">electronic</field>\n\t\t\t<field left="420.0" top="2" width="60.0" height="15.0" textAlign="AlignRight" format="amount">cash</field>\n\t\t\t<field left="480.0" top="2" width="70.0" height="15.0" textAlign="AlignRight" fontWeight="Bold" format="currency">total</field>\n        </band>\n\t\t<band height="25.0" canGrow="True" isVisibleParameter="printDetails">>\n\t\t\t<label left="20.0" top="0" width="60.0" height="15.0" fontSize="7" textAlign="AlignLeft">Lunch</label>\n\t\t\t<label left="20.0" top="12" width="60.0" height="15.0" fontSize="7" textAlign="AlignLeft">Dinner</label>\n\t\t\t<field left="40.0" top="0" width="40.0" height="15.0" fontSize="7" textAlign="AlignRight">num_orders_lunch</field>\n\t\t\t<field left="40.0" top="12" width="40.0" height="15.0" fontSize="7" textAlign="AlignRight">num_orders_dinner</field>\n\t\t\t<field left="80.0" top="0" width="40.0" height="15.0" fontSize="7" textAlign="AlignRight">num_covers_lunch</field>\n\t\t\t<field left="80.0" top="12" width="40.0" height="15.0" fontSize="7" textAlign="AlignRight">num_covers_dinner</field>\n\t\t\t<field left="120.0" top="0" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">take_away_lunch</field>\n\t\t\t<field left="120.0" top="12" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">take_away_dinner</field>\n\t\t\t<field left="180.0" top="0" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">table_lunch</field>\n\t\t\t<field left="180.0" top="12" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">table_dinner</field>\n\t\t\t<field left="240.0" top="0" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">amount_lunch</field>\n\t\t\t<field left="240.0" top="12" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">amount_dinner</field>\n\t\t\t<field left="300.0" top="0" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">discount_lunch</field>\n\t\t\t<field left="300.0" top="12" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">discount_dinner</field>\n\t\t\t<field left="360.0" top="0" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">electronic_lunch</field>\n\t\t\t<field left="360.0" top="12" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">electronic_dinner</field>\n\t\t\t<field left="420.0" top="0" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">cash_lunch</field>\n\t\t\t<field left="420.0" top="12" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">cash_dinner</field>\n\t\t\t<field left="480.0" top="0" width="70.0" height="15.0" fontSize="7" textAlign="AlignRight" fontWeight="Bold" format="currency">total_lunch</field>\n\t\t\t<field left="480.0" top="12" width="70.0" height="15.0" fontSize="7" textAlign="AlignRight" fontWeight="Bold" format="currency">total_dinner</field>\n        </band>\n    </details>\n    <pageFooter>\n        <band height="35.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Page:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.555+01	system	2026-12-07 21:05:05.555+01	system	0	46	D	sales_summary	it_IT	SALES_SUMMARY	Riepilogo vendite	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Riepilogo vendite</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">10.0</topMargin>\n        <bottomMargin type="float">10.0</bottomMargin>\n        <leftMargin type="float">10.0</leftMargin>\n        <rightMargin type="float">10.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tevent_id,\n    event_description,\n\tstart_date,\n\tend_date,\n    order_date,\n\tnum_orders_lunch,\n\tnum_orders_dinner,\n    num_orders_lunch + num_orders_dinner AS num_orders,\n\tnum_covers_lunch,\n\tnum_covers_dinner,\n    num_covers_lunch + num_covers_dinner AS num_covers,\n\ttake_away_lunch,\n\ttake_away_dinner,\n    take_away_lunch + take_away_dinner AS tot_take_away,\n\ttable_lunch,\n\ttable_dinner,\n    table_lunch + table_dinner AS tot_table,\n\tcash_lunch,\n\tcash_dinner,\n\tcash_lunch + cash_dinner AS tot_cash,\n\telectronic_lunch,\n\telectronic_dinner,\n\telectronic_lunch + electronic_dinner AS tot_electronic,\n\tamount_lunch,\n\tamount_dinner,\n    amount_lunch + amount_dinner AS amount,\n\tdiscount_lunch,\n\tdiscount_dinner,\n    discount_lunch + discount_dinner AS discount,\n\ttotal_lunch,\n\ttotal_dinner,\n    total_lunch + total_dinner AS total\nFROM company.vw_sales_summary\n        </select>\n\t\t<where>company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="event" description="Evento" type="int">event_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n        <fieldName>event</fieldName>\n        <fieldName>event_description</fieldName>\n\t\t<fieldName>start_date</fieldName>\n\t\t<fieldName>end_date</fieldName>\n\t\t<fieldName>order_date</fieldName>\n\t\t<fieldName>num_orders_lunch</fieldName>\n\t\t<fieldName>num_orders_dinner</fieldName>\n\t\t<fieldName>num_orders</fieldName>\n\t\t<fieldName>num_covers_lunch</fieldName>\n\t\t<fieldName>num_covers_dinner</fieldName>\n\t\t<fieldName>num_covers</fieldName>\n\t\t<fieldName>tot_take_away_lunch</fieldName>\n\t\t<fieldName>tot_take_away_dinner</fieldName>\n\t\t<fieldName>tot_take_away</fieldName>\n\t\t<fieldName>tot_table_lunch</fieldName>\n\t\t<fieldName>tot_table_dinner</fieldName>\n\t\t<fieldName>tot_table</fieldName>\n\t\t<fieldName>tot_cash_lunch</fieldName>\n\t\t<fieldName>tot_cash_dinner</fieldName>\n\t\t<fieldName>tot_cash</fieldName>\n\t\t<fieldName>tot_electronic_lunch</fieldName>\n\t\t<fieldName>tot_electronic_dinner</fieldName>\n\t\t<fieldName>tot_electronic</fieldName>\n\t\t<fieldName>amount_lunch</fieldName>\n\t\t<fieldName>amount_dinner</fieldName>\n\t\t<fieldName>amount</fieldName>\n\t\t<fieldName>discount_lunch</fieldName>\n\t\t<fieldName>discount_dinner</fieldName>\n\t\t<fieldName>discount</fieldName>\n\t\t<fieldName>total_lunch</fieldName>\n\t\t<fieldName>total_dinner</fieldName>\n\t\t<fieldName>total</fieldName>\n    </columns>\n    <parameters>\n\t\t<parameter type="bool" id="printDetails" default="False">Stampa dettagli giornalieri</parameter>\n    </parameters>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Azienda:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Data:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">RIEPILOGO VENDITE</label>\n\t\t</band>\n\t\t<band height="50">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Evento:</label>\n\t\t\t<field left="50.0" top="0.0" width="270.0" height="20.0">event_description</field>\n\t\t\t<label left="290.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Data inizio:</label>\n\t\t\t<field left="350.0" top="0.0" width="80.0" height="20.0">start_date</field>\n\t\t\t<label left="440.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Data fine:</label>\n\t\t\t<field left="490.0" top="0.0" width="80.0" height="20.0">end_date</field>\n\t\t\t<rectangle left="0.0" top="25.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="45.0" y1="25.0" x2="45.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="85.0" y1="25.0" x2="85.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="125.0" y1="25.0" x2="125.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="185.0" y1="25.0" x2="185.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="245.0" y1="25.0" x2="245.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="305.0" y1="25.0" x2="305.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="365.0" y1="25.0" x2="365.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="425.0" y1="25.0" x2="425.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="485.0" y1="25.0" x2="485.0" y2="40.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="3.0" top="27.0" width="37.0" height="20.0" fontWeight="Bold">Data</label>\n\t\t\t<label left="40.0" top="27.0" width="40.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Ordini</label>\n\t\t\t<label left="80.0" top="27.0" width="40.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Coperti</label>\n\t\t\t<label left="120.0" top="27.0" width="60.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Asporto</label>\n\t\t\t<label left="180.0" top="27.0" width="60.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Tavolo</label>\n\t\t\t<label left="240.0" top="27.0" width="60.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Importo</label>\n\t\t\t<label left="300.0" top="27.0" width="60.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Sconto</label>\n\t\t\t<label left="360.0" top="27.0" width="60.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">PE</label>\n\t\t\t<label left="420.0" top="27.0" width="60.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">PC</label>\n\t\t\t<label left="480.0" top="27.0" width="70.0" height="20.0" fontWeight="Bold" textAlign="AlignRight">Totale</label>\n\t\t</band>\n    </pageHeader>\n\t<groups>\n        <!-- groups are nested -->\n        <group field="event" reverse="False"><!-- event group -->\n            <groupHeader>\n            </groupHeader>\n\t\t\t<groupFooter>\n\t\t\t\t<band height="30.0" newPageAfter="True">\n\t\t\t\t\t<rectangle left="490.0" top="0.0" width="70.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<line x1="492.0" y1="21.0" x2="561.0" y2="21.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t\t\t<line x1="561.0" y1="2.0" x2="561.0" y2="22.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t\t\t<line x1="0.0" y1="0.0" x2="485.0" y2="0.0" lineWidth="0.5"/>\n\t\t\t\t\t<label left="0.0" top="5.0" width="50.0" height="20.0" fontWeight="Bold">Totali:</label>\n\t\t\t\t\t<summary function="sum" left="40.0" top="5.0" width="40.0" height="20.0" textAlign="AlignRight" fontWeight="Bold">num_orders</summary>\n\t\t\t\t\t<summary function="sum" left="80.0" top="5.0" width="40.0" height="20.0" textAlign="AlignRight" fontWeight="Bold">num_covers</summary>\n\t\t\t\t\t<summary function="sum" left="120.0" top="5.0" width="60.0" height="20.0" textAlign="AlignRight" fontWeight="Bold" format="amount">tot_take_away</summary>\n\t\t\t\t\t<summary function="sum" left="180.0" top="5.0" width="60.0" height="20.0" textAlign="AlignRight" fontWeight="Bold" format="amount">tot_table</summary>\n\t\t\t\t\t<summary function="sum" left="240.0" top="5.0" width="60.0" height="20.0" textAlign="AlignRight" fontWeight="Bold" format="amount">amount</summary>\n\t\t\t\t\t<summary function="sum" left="300.0" top="5.0" width="60.0" height="20.0" textAlign="AlignRight" fontWeight="Bold" format="amount">discount</summary>\n\t\t\t\t\t<summary function="sum" left="360.0" top="5.0" width="60.0" height="20.0" textAlign="AlignRight" fontWeight="Bold" format="amount">tot_electronic</summary>\n\t\t\t\t\t<summary function="sum" left="420.0" top="5.0" width="60.0" height="20.0" textAlign="AlignRight" fontWeight="Bold" format="amount">tot_cash</summary>\n\t\t\t\t\t<summary function="sum" left="480.0" top="5.0" width="70.0" height="20.0" textAlign="AlignRight" fontWeight="Bold" format="currency">total</summary>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n        </group>\n    </groups>\n    <details>\n        <band height="14.0" canGrow="True" isVisible="True">\n\t\t\t<field left="3.0" top="2" width="37.0" height="15.0" textAlign="AlignLeft">order_date</field>\n\t\t\t<field left="40.0" top="2" width="40.0" height="15.0" textAlign="AlignRight">num_orders</field>\n\t\t\t<field left="80.0" top="2" width="40.0" height="15.0" textAlign="AlignRight">num_covers</field>\n\t\t\t<field left="120.0" top="2" width="60.0" height="15.0" textAlign="AlignRight" format="amount">tot_take_away</field>\n\t\t\t<field left="180.0" top="2" width="60.0" height="15.0" textAlign="AlignRight" format="amount">tot_table</field>\n\t\t\t<field left="240.0" top="2" width="60.0" height="15.0" textAlign="AlignRight" format="amount">amount</field>\n\t\t\t<field left="300.0" top="2" width="60.0" height="15.0" textAlign="AlignRight" format="amount">discount</field>\n\t\t\t<field left="360.0" top="2" width="60.0" height="15.0" textAlign="AlignRight" format="amount">tot_electronic</field>\n\t\t\t<field left="420.0" top="2" width="60.0" height="15.0" textAlign="AlignRight" format="amount">tot_cash</field>\n\t\t\t<field left="480.0" top="2" width="70.0" height="15.0" textAlign="AlignRight" fontWeight="Bold" format="currency">total</field>\n        </band>\n\t\t<band height="25.0" canGrow="True" isVisibleParameter="printDetails">>\n\t\t\t<label left="20.0" top="0" width="60.0" height="15.0" fontSize="7" textAlign="AlignLeft">Pranzo</label>\n\t\t\t<label left="20.0" top="12" width="60.0" height="15.0" fontSize="7" textAlign="AlignLeft">Cena</label>\n\t\t\t<field left="40.0" top="0" width="40.0" height="15.0" fontSize="7" textAlign="AlignRight">num_orders_lunch</field>\n\t\t\t<field left="40.0" top="12" width="40.0" height="15.0" fontSize="7" textAlign="AlignRight">num_orders_dinner</field>\n\t\t\t<field left="80.0" top="0" width="40.0" height="15.0" fontSize="7" textAlign="AlignRight">num_covers_lunch</field>\n\t\t\t<field left="80.0" top="12" width="40.0" height="15.0" fontSize="7" textAlign="AlignRight">num_covers_dinner</field>\n\t\t\t<field left="120.0" top="0" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">tot_take_away_lunch</field>\n\t\t\t<field left="120.0" top="12" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">tot_take_away_dinner</field>\n\t\t\t<field left="180.0" top="0" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">tot_table_lunch</field>\n\t\t\t<field left="180.0" top="12" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">tot_table_dinner</field>\n\t\t\t<field left="240.0" top="0" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">amount_lunch</field>\n\t\t\t<field left="240.0" top="12" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">amount_dinner</field>\n\t\t\t<field left="300.0" top="0" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">discount_lunch</field>\n\t\t\t<field left="300.0" top="12" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">discount_dinner</field>\n\t\t\t<field left="360.0" top="0" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">tot_electronic_lunch</field>\n\t\t\t<field left="360.0" top="12" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">tot_electronic_dinner</field>\n\t\t\t<field left="420.0" top="0" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">tot_cash_lunch</field>\n\t\t\t<field left="420.0" top="12" width="60.0" height="15.0" fontSize="7" textAlign="AlignRight" format="amount">tot_cash_dinner</field>\n\t\t\t<field left="480.0" top="0" width="70.0" height="15.0" fontSize="7" textAlign="AlignRight" fontWeight="Bold" format="currency">total_lunch</field>\n\t\t\t<field left="480.0" top="12" width="70.0" height="15.0" fontSize="7" textAlign="AlignRight" fontWeight="Bold" format="currency">total_dinner</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="40.0">\n\t\t\t<line x1="0.0" y1="5.0" x2="310.0" y2="5.0" lineWidth="0.5"/>\n\t\t\t<label left="5.0" top="10.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">PE = Pagamento elettronico</label>\n\t\t\t<label left="5.0" top="20.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">PC = Pagamento in contanti</label>\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="35.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Pagina:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.558+01	system	2026-12-07 21:05:05.558+01	system	0	47	D	statistic_sales	en_US	STATISTICS	Sales statistics	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Sales statistics</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">10.0</topMargin>\n        <bottomMargin type="float">10.0</bottomMargin>\n        <leftMargin type="float">10.0</leftMargin>\n        <rightMargin type="float">10.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\toh.event_id\t\t\t\t\tAS event_id, \n\tev.description \t\t\t\tAS event_description,\n\tev.start_date\t\t\t\tAS start_date,\n\tev.end_date\t\t\t\t\tAS end_date,\n    oh.stat_order_date\t\t\tAS stat_order_date,\n\toh.order_number\t\t\t\tAS order_number,\n\toh.order_date\t\t\t\tAS order_date,\n\toh.order_time\t\t\t\tAS order_time,\n\tit.department_id\t\t\t\tAS department_id,\n    dp.description \t\t\t\tAS department_description,\n\tdp.sorting\t\t\t\t\tAS dep_sort,\n    ol.item_id\t\t\t\t\tAS item_id,\n    it.description \t\t\t\tAS item_description,\n\tol.variants\t\t\t\t\tAS variants,\n\tit.has_inventory_control \tAS inventory_control,\n\tit.has_delivered_control \tAS delivered_control,\n\tCASE \n\t\tWHEN oh.stat_order_day_part = 'L' THEN ol.quantity\n\t\tELSE 0\n\tEND\t\t\t\t\t\t\tAS quantity_lunch,\n\tCASE \n\t\tWHEN oh.stat_order_day_part = 'D' THEN ol.quantity\n\t\tELSE 0\n\tEND\t\t\t\t\t\t\tAS quantity_dinner,\n    ol.quantity \t\t\t\tAS quantity,\n\tCASE \n\t\tWHEN oh.stat_order_day_part = 'L' THEN ol.amount\n\t\tELSE 0\n\tEND\t \t\t\t\t\t\tAS amount_lunch,\n\tCASE \n\t\tWHEN oh.stat_order_day_part = 'D' THEN ol.amount\n\t\tELSE 0\n\tEND\t\t\t \t\t\t\tAS amount_dinner,\n    ol.amount \t\t\t\t\tAS amount\nFROM order_line ol\nJOIN order_header oh ON oh.order_header_id = ol.order_header_id\nJOIN event ev ON oh.event_id = ev.event_id\nJOIN item it ON ol.item_id = it.item_id\nJOIN department dp ON it.department_id = dp.department_id\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n\t\t\t<condition code="event_id" description="Event" type="int">oh.event_id</condition>\n       \t\t<condition code="event_description" description="Event description" type="str">ev.description</condition>\n\t\t\t<condition code="stat_order_date" description="Day" type="date">oh.stat_order_date</condition>\n\t\t\t<condition code="department_description" description="Department" type="str">dp.description</condition>\n\t\t\t<condition code="item" description="Item" type="int">ol.item_id</condition>\n\t\t\t<condition code="item_description" description="Item description" type="str">it.description</condition>\n\t\t\t<condition code="inventory_control" description="Stock control" type="bool">it.has_inventory_control</condition>\n\t\t\t<condition code="delivered_control" description="Unload control" type="bool">it.has_delivered_control</condition>\n\t\t\t<condition code="quantity" description="Quantity" type="int">ol.quantity</condition>\n\t\t\t<condition code="amount" description="Amount" type="float">ol.amount</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset --> \n        <fieldName>event_id</fieldName>\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>start_date</fieldName>\n\t\t<fieldName>end_date</fieldName>\n        <fieldName>stat_order_date</fieldName>\n\t\t<fieldName>order_number</fieldName>\n\t\t<fieldName>order_date</fieldName>\n\t\t<fieldName>order_time</fieldName>\n\t\t<fieldName>department_id</fieldName>\n\t\t<fieldName>department_description</fieldName>\n\t\t<fieldName>dep_sort</fieldName>\n\t\t<fieldName>item_id</fieldName>\n\t\t<fieldName>item_description</fieldName>\n\t\t<fieldName>variants</fieldName>\n\t\t<fieldName>inventory_control</fieldName>\n\t\t<fieldName>delivered_control</fieldName>\n\t\t<fieldName>quantity_lunch</fieldName>\n\t\t<fieldName>quantity_dinner</fieldName>\n\t\t<fieldName>quantity</fieldName>\n\t\t<fieldName>amount_lunch</fieldName>\n\t\t<fieldName>amount_dinner</fieldName>\n\t\t<fieldName>amount</fieldName>\n    </columns>\n\t<sorting> \n\t\t<sort field="order_time"/>\n\t</sorting>\n    <parameters>\n\t\t<parameter type="list" id="printLevel" default="1" items="1:Date|2:Date/Department|3:Date/Department/Item|4:Date/Department/Item/Order line">Grouping level</parameter>\n    </parameters>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Company:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="500.0" top="0.0" width="25.0" height="15.0">Date:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">SALES STATISTICS</label>\n\t\t</band>\n\t\t<band height="20">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Event:</label>\n\t\t\t<field left="50.0" top="0.0" width="270.0" height="20.0">event_description</field>\n\t\t\t<label left="290.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Start date:</label>\n\t\t\t<field left="350.0" top="0.0" width="80.0" height="20.0">start_date</field>\n\t\t\t<label left="440.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">End date:</label>\n\t\t\t<field left="490.0" top="0.0" width="80.0" height="20.0">end_date</field>\n\t\t</band>\n\t\t<band height="15">\n\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] == '1':\n\tband[2].isVisible = False # Department label\n\tband[4].isVisible = False # vertical line\nelse:\n\tband[2].isVisible = True # Department label\n\tband[4].isVisible = True # vertical line\n\t\t\t</execute>\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="5.0" top="3.0" width="50.0" height="15.0" fontWeight="Bold">Date</label>\n\t\t\t<label left="60.0" top="3.0" width="70.0" height="15.0" fontWeight="Bold">Department</label>\n\t\t\t<label left="120.0" top="3.0" width="180.0" height="15.0" fontWeight="Bold">Item</label>\n\t\t\t<line x1="55.0" y1="0.0" x2="55.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="115.0" y1="0.0" x2="115.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="265.0" y1="0.0" x2="265.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="305.0" y1="0.0" x2="305.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="345.0" y1="0.0" x2="345.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="380.0" y1="0.0" x2="380.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="445.0" y1="0.0" x2="445.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="505.0" y1="0.0" x2="505.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="270.0" top="3.0" width="30.0" height="15.0" fontWeight="Normal" textAlign="AlignRight">LQ</label>\n\t\t\t<label left="305.0" top="3.0" width="30.0" height="15.0" fontWeight="Normal" textAlign="AlignRight">DQ</label>\n\t\t\t<label left="340.0" top="3.0" width="30.0" height="15.0" fontWeight="Normal" textAlign="AlignRight">TQ</label>\n\t\t\t<label left="400.0" top="3.0" width="30.0" height="15.0" fontWeight="Normal" textAlign="AlignRight">LA</label>\n\t\t\t<label left="460.0" top="3.0" width="30.0" height="15.0" fontWeight="Normal" textAlign="AlignRight">DA</label>\n\t\t\t<label left="520.0" top="3.0" width="30.0" height="15.0" fontWeight="Normal" textAlign="AlignRight">TA</label>\n\t\t</band>\n\t\t<band height="15">\n\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] == '4':\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<rectangle left="45.0" top="0.0" width="220.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="90.0" y1="0.0" x2="90.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="125.0" y1="0.0" x2="125.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="50.0" top="2.0" width="35.0" height="15.0" fontWeight="Bold">Order n.</label>\n\t\t\t<label left="95.0" top="2.0" width="30.0" height="15.0" fontWeight="Bold">Time</label>\n\t\t\t<label left="130.0" top="2.0" width="150.0" height="15.0" fontWeight="Bold">Order item</label>\n\t\t</band>\n\t\t<band height="5"><!-- only for space -->\n\t\t</band>\n    </pageHeader>\n\t<groups>\n\t\t<!-- groups are nested -->\n        <group field="event_id" reverse="False">\n\t\t\t<groupFooter>\n\t\t\t\t<band height="30.0" newPageAfter="True" restartPageNumber="False">\n\t\t\t\t\t<rectangle left="0.0" top="10.0" width="485.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<label left="5.0" top="12.0" width="45.0" height="15.0" fontWeight="Bold">Event:</label>\n\t\t\t\t\t<field left="50.0" top="12.0" width="400.0" height="15.0">event_description</field>\n\t\t\t\t\t<rectangle left="490.0" top="10.0" width="70.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<line x1="492.0" y1="26.0" x2="561.0" y2="26.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t\t\t<line x1="561.0" y1="12.0" x2="561.0" y2="27.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t\t\t<label left="450.0" top="12.0" width="50.0" height="15.0" fontWeight="Bold">Total:</label>\n\t\t\t\t\t<summary function="sum" left="440.0" top="12.0" width="110.0" height="15.0" textAlign="AlignRight" fontWeight="Bold" format="currency">amount</summary>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n\t\t<group field="stat_order_date" reverse="False">\n\t\t\t<groupFooter>\n\t\t\t\t<band height="12.0">\n\t\t\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] == '1':\n\tband[0].isVisible = False\n\tband[2].isVisible = False\nelse:\n\tband[0].isVisible = True\n\tband[2].isVisible = True\n\t\t\t\t\t</execute>\n\t\t\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="12.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<field left="5.0" top="1.0" width="160.0" height="10.0" format="dd/MM/yyyy dddd">stat_order_date</field>\n\t\t\t\t\t<label left="120.0" top="1.0" width="50.0" height="10.0" fontWeight="Bold">Total</label>\n\t\t\t\t\t<summary function="sum" left="370.0" top="1.0" width="60.0" height="10.0" textAlign="AlignRight" fontWeight="Normal" format="amount">amount_lunch</summary>\n\t\t\t\t\t<summary function="sum" left="430.0" top="1.0" width="60.0" height="10.0" textAlign="AlignRight" fontWeight="Normal" format="amount">amount_dinner</summary>\n\t\t\t\t\t<summary function="sum" left="490.0" top="1.0" width="60.0" height="10.0" textAlign="AlignRight" fontWeight="Bold" format="amount">amount</summary>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n\t\t<group field="dep_sort" reverse="False">\n\t\t\t<groupFooter>\n\t\t\t\t<band height="12.0">\n\t\t\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] in ('3', '4'):\n\tband[0].isVisible = True\n\tband[1].isVisible = True\nelse:\n\tband[0].isVisible = False\n\tband[1].isVisible = False\n\nif report.parameter['printLevel'] == '1':\n\tband.isVisible = False\nelse:\n\tband.isVisible = True\n\t\t\t\t\t</execute>\n\t\t\t\t\t<rectangle left="55.0" top="0.0" width="505.0" height="12.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<label left="120.0" top="1.0" width="50.0" height="10.0" fontWeight="Bold">Total</label>\n\t\t\t\t\t<field left="5.0" top="1.0" width="60.0" height="10.0" format="dd/MM/yyyy" suppressRepeated="True">stat_order_date</field>\n\t\t\t\t\t<field left="60.0" top="1.0" width="90.0" height="10.0">department_description</field>\n\t\t\t\t\t<summary function="sum" left="370.0" top="1.0" width="60.0" height="10.0" textAlign="AlignRight" fontWeight="Normal" format="amount">amount_lunch</summary>\n\t\t\t\t\t<summary function="sum" left="430.0" top="1.0" width="60.0" height="10.0" textAlign="AlignRight" fontWeight="Normal" format="amount">amount_dinner</summary>\n\t\t\t\t\t<summary function="sum" left="490.0" top="1.0" width="60.0" height="10.0" textAlign="AlignRight" fontWeight="Bold" format="amount">amount</summary>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n\t\t<group field="item_id" reverse="False">\n\t\t\t<groupFooter>\n\t\t\t\t<band height="12.0" canGrow="True">\n\t\t\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] in ('3', '4'):\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\nif report.parameter['printLevel'] == '4':\n\tband[0].isVisible = True\n\tband[2].isVisible = False\nelse:\n\tband[0].isVisible = False\n\tband[2].isVisible = True\n\t\t\t\t\t</execute>\n\t\t\t\t\t<rectangle left="115.0" top="0.0" width="445.0" height="12.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<field left="5.0" top="1.0" width="60.0" height="10.0" format="dd/MM/yyyy" suppressRepeated="True">stat_order_date</field>\n\t\t\t\t\t<field left="60.0" top="1.0" width="90.0" height="10.0" suppressRepeated="True">department_description</field>\n\t\t\t\t\t<field left="120.0" top="1.0" width="160.0" height="10.0">item_description</field>\n\t\t\t\t\t<summary function="sum" left="265.0" top="1.0" width="35.0" height="10.0" textAlign="AlignRight" fontWeight="Normal" format="quantity">quantity_lunch</summary>\n\t\t\t\t\t<summary function="sum" left="300.0" top="1.0" width="35.0" height="10.0" textAlign="AlignRight" fontWeight="Normal" format="quantity">quantity_dinner</summary>\n\t\t\t\t\t<summary function="sum" left="335.0" top="1.0" width="35.0" height="10.0" textAlign="AlignRight" fontWeight="Bold" format="quantity">quantity</summary>\n\t\t\t\t\t<summary function="sum" left="370.0" top="1.0" width="60.0" height="10.0" textAlign="AlignRight" fontWeight="Normal" format="amount">amount_lunch</summary>\n\t\t\t\t\t<summary function="sum" left="430.0" top="1.0" width="60.0" height="10.0" textAlign="AlignRight" fontWeight="Normal" format="amount">amount_dinner</summary>\n\t\t\t\t\t<summary function="sum" left="490.0" top="1.0" width="60.0" height="10.0" textAlign="AlignRight" fontWeight="Bold" format="amount">amount</summary>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n    </groups>\n    <details>\n        <band height="12.0" canGrow="True">\n\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] == '4':\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<field left="5.0" top="0.0" width="60.0" height="10.0" format="dd/MM/yyyy" suppressRepeated="True">stat_order_date</field>\n\t\t\t<field left="50.0" top="0" width="30.0" height="10.0" textAlign="AlignRight">order_number</field>\n\t\t\t<field left="90.0" top="0" width="30.0" height="10.0" textAlign="AlignRight" format="hh:mm">order_time</field>\n\t\t\t<field left="130.0" top="0" width="150.0" height="10.0" textAlign="AlignLeft">item_description</field>\n\t\t\t<field left="265.0" top="0" width="35.0" height="10.0" textAlign="AlignRight" format="quantity">quantity_lunch</field>\n\t\t\t<field left="300.0" top="0" width="35.0" height="10.0" textAlign="AlignRight" format="quantity">quantity_dinner</field>\n\t\t\t<field left="335.0" top="0" width="35.0" height="10.0" textAlign="AlignRight" format="quantity">quantity</field>\n\t\t\t<field left="370.0" top="0" width="60.0" height="10.0" textAlign="AlignRight" format="amount">amount_lunch</field>\n\t\t\t<field left="430.0" top="0" width="60.0" height="10.0" textAlign="AlignRight" format="amount">amount_dinner</field>\n\t\t\t<field left="490.0" top="0" width="60.0" height="10.0" textAlign="AlignRight" format="amount">amount</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="50.0">\n\t\t\t<label left="5.0" top="10.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">LQ = Lunch quantity</label>\n\t\t\t<label left="5.0" top="20.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">DQ = Dinner quantity</label>\n\t\t\t<label left="5.0" top="30.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">TQ = Total quantity</label>\n\t\t\t<label left="130.0" top="10.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">LA = Lunch amount</label>\n\t\t\t<label left="130.0" top="20.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">DA = Dinner amount</label>\n\t\t\t<label left="130.0" top="30.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">TA = Total amount</label>\n\t\t\t<label left="5.0" top="40.0" width="300.0" height="10.0" fontItalic="True" fontSize="6">Departments grouped by sorting index</label>\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="35.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Page:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.561+01	system	2026-12-07 21:05:05.561+01	system	0	48	D	statistic_sales	it_IT	STATISTICS	Stampa statistiche di vendita	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Statistiche di vendita</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">10.0</topMargin>\n        <bottomMargin type="float">10.0</bottomMargin>\n        <leftMargin type="float">10.0</leftMargin>\n        <rightMargin type="float">10.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\toh.event_id\t\t\t\t\tAS event_id, \n\tev.description \t\t\t\tAS event_description,\n\tev.start_date\t\t\t\tAS start_date,\n\tev.end_date\t\t\t\t\tAS end_date,\n    oh.stat_order_date\t\t\tAS stat_order_date,\n\toh.order_number\t\t\t\tAS order_number,\n\toh.order_date\t\t\t\tAS order_date,\n\toh.order_time\t\t\t\tAS order_time,\n\tit.department_id\t\t\tAS department_id,\n    dp.description \t\t\t\tAS department_description,\n\tdp.sorting\t\t\t\t\tAS dep_sort,\n    ol.item_id\t\t\t\t\tAS item_id,\n    it.description \t\t\t\tAS item_description,\n\tol.variants\t\t\t\t\tAS variants,\n\tit.has_inventory_control \tAS inventory_control,\n\tit.has_delivered_control \tAS delivered_control,\n\tCASE \n\t\tWHEN oh.stat_order_day_part = 'L' THEN ol.quantity\n\t\tELSE 0\n\tEND\t\t\t\t\t\t\tAS quantity_lunch,\n\tCASE \n\t\tWHEN oh.stat_order_day_part = 'D' THEN ol.quantity\n\t\tELSE 0\n\tEND\t\t\t\t\t\t\tAS quantity_dinner,\n    ol.quantity \t\t\t\tAS quantity,\n\tCASE \n\t\tWHEN oh.stat_order_day_part = 'L' THEN ol.amount\n\t\tELSE 0\n\tEND\t \t\t\t\t\t\tAS amount_lunch,\n\tCASE \n\t\tWHEN oh.stat_order_day_part = 'D' THEN ol.amount\n\t\tELSE 0\n\tEND\t\t\t \t\t\t\tAS amount_dinner,\n    ol.amount \t\t\t\t\tAS amount\nFROM order_line ol\nJOIN order_header oh ON oh.order_header_id = ol.order_header_id\nJOIN event ev ON oh.event_id = ev.event_id\nJOIN item it ON ol.item_id = it.item_id\nJOIN department dp ON it.department_id = dp.department_id\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n\t\t\t<condition code="event_id" description="Evento" type="int">oh.event_id</condition>\n       \t\t<condition code="event_description" description="Descrizione evento" type="str">ev.description</condition>\n\t\t\t<condition code="stat_order_date" description="Giorno" type="date">oh.stat_order_date</condition>\n\t\t\t<condition code="department_description" description="Reparto" type="str">dp.description</condition>\n\t\t\t<condition code="item" description="Articolo" type="int">ol.item_id</condition>\n\t\t\t<condition code="item_description" description="Descrizione articolo" type="str">it.description</condition>\n\t\t\t<condition code="inventory_control" description="Controllo inventario" type="bool">it.has_inventory_control</condition>\n\t\t\t<condition code="delivered_control" description="Controllo consegnato" type="bool">it.has_delivered_control</condition>\n\t\t\t<condition code="quantity" description="Quantità" type="int">ol.quantity</condition>\n\t\t\t<condition code="amount" description="Importo" type="float">ol.amount</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset --> \n        <fieldName>event_id</fieldName>\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>start_date</fieldName>\n\t\t<fieldName>end_date</fieldName>\n        <fieldName>stat_order_date</fieldName>\n\t\t<fieldName>order_number</fieldName>\n\t\t<fieldName>order_date</fieldName>\n\t\t<fieldName>order_time</fieldName>\n\t\t<fieldName>department_id</fieldName>\n\t\t<fieldName>department_description</fieldName>\n\t\t<fieldName>dep_sort</fieldName>\n\t\t<fieldName>item_id</fieldName>\n\t\t<fieldName>item_description</fieldName>\n\t\t<fieldName>variants</fieldName>\n\t\t<fieldName>inventory_control</fieldName>\n\t\t<fieldName>delivered_control</fieldName>\n\t\t<fieldName>quantity_lunch</fieldName>\n\t\t<fieldName>quantity_dinner</fieldName>\n\t\t<fieldName>quantity</fieldName>\n\t\t<fieldName>amount_lunch</fieldName>\n\t\t<fieldName>amount_dinner</fieldName>\n\t\t<fieldName>amount</fieldName>\n    </columns>\n\t<sorting> \n\t\t<sort field="order_time"/>\n\t</sorting>\n    <parameters>\n\t\t<parameter type="list" id="printLevel" default="1" items="1:Data|2:Data/Reparto|3:Data/Reparto/Articolo|4:Data/Reparto/Articolo/Riga d'ordine">Livello di raggruppamento</parameter>\n    </parameters>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Azienda:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="490.0" top="0.0" width="25.0" height="15.0">Data:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">STATISTICHE DI VENDITA</label>\n\t\t</band>\n\t\t<band height="20">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Evento:</label>\n\t\t\t<field left="50.0" top="0.0" width="270.0" height="20.0">event_description</field>\n\t\t\t<label left="290.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Data inizio:</label>\n\t\t\t<field left="350.0" top="0.0" width="80.0" height="20.0">start_date</field>\n\t\t\t<label left="440.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Data fine:</label>\n\t\t\t<field left="490.0" top="0.0" width="80.0" height="20.0">end_date</field>\n\t\t</band>\n\t\t<band height="15">\n\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] == '1':\n\tband[2].isVisible = False # Department label\n\tband[4].isVisible = False # vertical line\nelse:\n\tband[2].isVisible = True # Department label\n\tband[4].isVisible = True # vertical line\n\t\t\t</execute>\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="5.0" top="3.0" width="50.0" height="15.0" fontWeight="Bold">Data</label>\n\t\t\t<label left="60.0" top="3.0" width="70.0" height="15.0" fontWeight="Bold">Reparto</label>\n\t\t\t<label left="120.0" top="3.0" width="180.0" height="15.0" fontWeight="Bold">Articolo</label>\n\t\t\t<line x1="55.0" y1="0.0" x2="55.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="115.0" y1="0.0" x2="115.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="265.0" y1="0.0" x2="265.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="305.0" y1="0.0" x2="305.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="345.0" y1="0.0" x2="345.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="380.0" y1="0.0" x2="380.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="445.0" y1="0.0" x2="445.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="505.0" y1="0.0" x2="505.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="270.0" top="3.0" width="30.0" height="15.0" fontWeight="Normal" textAlign="AlignRight">QP</label>\n\t\t\t<label left="305.0" top="3.0" width="30.0" height="15.0" fontWeight="Normal" textAlign="AlignRight">QC</label>\n\t\t\t<label left="340.0" top="3.0" width="30.0" height="15.0" fontWeight="Normal" textAlign="AlignRight">QT</label>\n\t\t\t<label left="400.0" top="3.0" width="30.0" height="15.0" fontWeight="Normal" textAlign="AlignRight">IP</label>\n\t\t\t<label left="460.0" top="3.0" width="30.0" height="15.0" fontWeight="Normal" textAlign="AlignRight">IC</label>\n\t\t\t<label left="520.0" top="3.0" width="30.0" height="15.0" fontWeight="Normal" textAlign="AlignRight">IT</label>\n\t\t</band>\n\t\t<band height="15">\n\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] == '4':\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<rectangle left="45.0" top="0.0" width="220.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="90.0" y1="0.0" x2="90.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="125.0" y1="0.0" x2="125.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="50.0" top="2.0" width="35.0" height="15.0" fontWeight="Bold">Ordine</label>\n\t\t\t<label left="95.0" top="2.0" width="30.0" height="15.0" fontWeight="Bold">Ora</label>\n\t\t\t<label left="130.0" top="2.0" width="150.0" height="15.0" fontWeight="Bold">Articolo</label>\n\t\t\t</band>\n\t\t<band height="5"><!-- only for space -->\n\t\t</band>\n    </pageHeader>\n\t<groups>\n\t\t<!-- groups are nested -->\n        <group field="event_id" reverse="False">\n\t\t\t<groupFooter>\n\t\t\t\t<band height="30.0" newPageAfter="True" restartPageNumber="False">\n\t\t\t\t\t<rectangle left="0.0" top="10.0" width="485.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<label left="5.0" top="12.0" width="45.0" height="15.0" fontWeight="Bold">Event:</label>\n\t\t\t\t\t<field left="50.0" top="12.0" width="400.0" height="15.0">event_description</field>\n\t\t\t\t\t<rectangle left="490.0" top="10.0" width="70.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<line x1="492.0" y1="26.0" x2="561.0" y2="26.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t\t\t<line x1="561.0" y1="12.0" x2="561.0" y2="27.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t\t\t<label left="450.0" top="12.0" width="50.0" height="15.0" fontWeight="Bold">Totale:</label>\n\t\t\t\t\t<summary function="sum" left="440.0" top="12.0" width="110.0" height="15.0" textAlign="AlignRight" fontWeight="Bold" format="currency">amount</summary>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n\t\t<group field="stat_order_date" reverse="False">\n\t\t\t<groupFooter>\n\t\t\t\t<band height="12.0">\n\t\t\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] == '1':\n\tband[0].isVisible = False\n\tband[2].isVisible = False\nelse:\n\tband[0].isVisible = True\n\tband[2].isVisible = True\n\t\t\t\t\t</execute>\n\t\t\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="12.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<field left="5.0" top="1.0" width="160.0" height="10.0" format="dd/MM/yyyy dddd">stat_order_date</field>\n\t\t\t\t\t<label left="120.0" top="1.0" width="50.0" height="10.0" fontWeight="Bold">Totale</label>\n\t\t\t\t\t<summary function="sum" left="370.0" top="1.0" width="60.0" height="10.0" textAlign="AlignRight" fontWeight="Normal" format="amount">amount_lunch</summary>\n\t\t\t\t\t<summary function="sum" left="430.0" top="1.0" width="60.0" height="10.0" textAlign="AlignRight" fontWeight="Normal" format="amount">amount_dinner</summary>\n\t\t\t\t\t<summary function="sum" left="490.0" top="1.0" width="60.0" height="10.0" textAlign="AlignRight" fontWeight="Bold" format="amount">amount</summary>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n\t\t<group field="dep_sort" reverse="False">\n\t\t\t<groupFooter>\n\t\t\t\t<band height="12.0">\n\t\t\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] in ('3', '4'):\n\tband[0].isVisible = True\n\tband[1].isVisible = True\nelse:\n\tband[0].isVisible = False\n\tband[1].isVisible = False\n\nif report.parameter['printLevel'] == '1':\n\tband.isVisible = False\nelse:\n\tband.isVisible = True\n\t\t\t\t\t</execute>\n\t\t\t\t\t<rectangle left="55.0" top="0.0" width="505.0" height="12.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<label left="120.0" top="1.0" width="50.0" height="10.0" fontWeight="Bold">Totale</label>\n\t\t\t\t\t<field left="5.0" top="1.0" width="60.0" height="10.0" format="dd/MM/yyyy" suppressRepeated="True">stat_order_date</field>\n\t\t\t\t\t<field left="60.0" top="1.0" width="90.0" height="10.0">department_description</field>\n\t\t\t\t\t<summary function="sum" left="370.0" top="1.0" width="60.0" height="10.0" textAlign="AlignRight" fontWeight="Normal" format="amount">amount_lunch</summary>\n\t\t\t\t\t<summary function="sum" left="430.0" top="1.0" width="60.0" height="10.0" textAlign="AlignRight" fontWeight="Normal" format="amount">amount_dinner</summary>\n\t\t\t\t\t<summary function="sum" left="490.0" top="1.0" width="60.0" height="10.0" textAlign="AlignRight" fontWeight="Bold" format="amount">amount</summary>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n\t\t<group field="item_id" reverse="False">\n\t\t\t<groupFooter>\n\t\t\t\t<band height="12.0" canGrow="True">\n\t\t\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] in ('3', '4'):\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\nif report.parameter['printLevel'] == '4':\n\tband[0].isVisible = True\n\tband[2].isVisible = False\nelse:\n\tband[0].isVisible = False\n\tband[2].isVisible = True\n\t\t\t\t\t</execute>\n\t\t\t\t\t<rectangle left="115.0" top="0.0" width="445.0" height="12.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<field left="5.0" top="1.0" width="60.0" height="10.0" format="dd/MM/yyyy" suppressRepeated="True">stat_order_date</field>\n\t\t\t\t\t<field left="60.0" top="1.0" width="90.0" height="10.0" suppressRepeated="True">department_description</field>\n\t\t\t\t\t<field left="120.0" top="1.0" width="160.0" height="10.0">item_description</field>\n\t\t\t\t\t<summary function="sum" left="265.0" top="1.0" width="35.0" height="10.0" textAlign="AlignRight" fontWeight="Normal" format="quantity">quantity_lunch</summary>\n\t\t\t\t\t<summary function="sum" left="300.0" top="1.0" width="35.0" height="10.0" textAlign="AlignRight" fontWeight="Normal" format="quantity">quantity_dinner</summary>\n\t\t\t\t\t<summary function="sum" left="335.0" top="1.0" width="35.0" height="10.0" textAlign="AlignRight" fontWeight="Bold" format="quantity">quantity</summary>\n\t\t\t\t\t<summary function="sum" left="370.0" top="1.0" width="60.0" height="10.0" textAlign="AlignRight" fontWeight="Normal" format="amount">amount_lunch</summary>\n\t\t\t\t\t<summary function="sum" left="430.0" top="1.0" width="60.0" height="10.0" textAlign="AlignRight" fontWeight="Normal" format="amount">amount_dinner</summary>\n\t\t\t\t\t<summary function="sum" left="490.0" top="1.0" width="60.0" height="10.0" textAlign="AlignRight" fontWeight="Bold" format="amount">amount</summary>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n    </groups>\n    <details>\n        <band height="12.0" canGrow="True">\n\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] == '4':\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<field left="5.0" top="0.0" width="60.0" height="10.0" format="dd/MM/yyyy" suppressRepeated="True">stat_order_date</field>\n\t\t\t<field left="50.0" top="0" width="30.0" height="10.0" textAlign="AlignRight">order_number</field>\n\t\t\t<field left="90.0" top="0" width="30.0" height="10.0" textAlign="AlignRight" format="hh:mm">order_time</field>\n\t\t\t<field left="130.0" top="0" width="150.0" height="10.0" textAlign="AlignLeft">item_description</field>\n\t\t\t<field left="265.0" top="0" width="35.0" height="10.0" textAlign="AlignRight" format="quantity">quantity_lunch</field>\n\t\t\t<field left="300.0" top="0" width="35.0" height="10.0" textAlign="AlignRight" format="quantity">quantity_dinner</field>\n\t\t\t<field left="335.0" top="0" width="35.0" height="10.0" textAlign="AlignRight" format="quantity">quantity</field>\n\t\t\t<field left="370.0" top="0" width="60.0" height="10.0" textAlign="AlignRight" format="amount">amount_lunch</field>\n\t\t\t<field left="430.0" top="0" width="60.0" height="10.0" textAlign="AlignRight" format="amount">amount_dinner</field>\n\t\t\t<field left="490.0" top="0" width="60.0" height="10.0" textAlign="AlignRight" format="amount">amount</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="50.0">\n\t\t\t<label left="5.0" top="10.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">QP = Quantità pranzo</label>\n\t\t\t<label left="5.0" top="20.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">QC = Quantità cena</label>\n\t\t\t<label left="5.0" top="30.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">QT = Quantità totale</label>\n\t\t\t<label left="130.0" top="10.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">IP = Importo pranzo</label>\n\t\t\t<label left="130.0" top="20.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">IC = Importo cena</label>\n\t\t\t<label left="130.0" top="30.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">IT = Importo totale</label>\n\t\t\t<label left="5.0" top="40.0" width="300.0" height="10.0" fontItalic="True" fontSize="6">I reparti sono raggruppati per ordinamento</label>\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="35.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Pagina:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.566+01	system	2026-12-07 21:05:05.566+01	system	0	49	D	statistics_consumption	en_US	STATISTICS	Consumption statistics	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Consumption statistics</documentName>\n\t\t<lang type="str">EN</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">10.0</topMargin>\n        <bottomMargin type="float">10.0</bottomMargin>\n        <leftMargin type="float">10.0</leftMargin>\n        <rightMargin type="float">10.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tol.event_id\t\t\t\t\tAS event_id, \n\tev.description \t\t\t\tAS event_description,\n\tev.start_date\t\t\t\tAS start_date,\n\tev.end_date\t\t\t\t\tAS end_date,\n    ol.event_date\t\t\t\tAS stat_order_date,\n\toh.order_number\t\t\t\tAS order_number,\n\toh.order_date\t\t\t\tAS order_date,\n\toh.order_time\t\t\t\tAS order_time,\n\tohd.department_id\t\t\tAS department_id,\n    dp.description \t\t\t\tAS department_description,\n\tdp.sorting\t\t\t\t\tAS dep_sort,\n\tol.item_id\t\t\t\t\tAS item_id,\n    it.description \t\t\t\tAS item_description,\n\tit.has_inventory_control\t\tAS inventory_control,\n\tit.has_delivered_control \tAS delivered_control,\n\tik.description\t\t\t\tAS kit_description,\n\tol.kit_quantity\t\t\t\tAS kit_quantity,\n\tli.description\t\t\t\tAS line_item,\n\tol.quantity_lunch\t\t\tAS quantity_lunch,\n\tol.quantity_dinner\t\t\tAS quantity_dinner,\n\tol.quantity\t\t\t\t\tAS quantity\nFROM (\n\tSELECT\n\t\tl.order_line_department_id \t\tAS order_line_id,\n\t\tl.order_header_Department_id\t\tAS order_header_Department_id,\n\t\tl.event_id\t\t\t\t\t\tAS event_id,\n\t\tl.event_date\t\t\t\t\t\tAS event_date,\n\t\tcoalesce(k.part_id, l.item_id)\tAS item_id,\n\t\tk.item_id\t\t\t\t\t\tAS kit_id,\n\t\tk.quantity\t\t\t\t\t\tAS kit_quantity,\n\t\tl.item_id\t\t\t\t\t\tAS line_item,\n\t\tCASE \n\t\t\tWHEN l.day_part = 'L' THEN l.delivered_quantity * coalesce(k.quantity, 1.0)\n\t\t\tELSE 0.0\n\t\tEND\t\t\t\t\t\t\t\tAS quantity_lunch,\n\t\tCASE \n\t\t\tWHEN l.day_part = 'D' THEN l.delivered_quantity * coalesce(k.quantity, 1.0)\n\t\t\tELSE 0.0\n\t\tEND\t\t\t\t\t\t\t\tAS quantity_dinner,\n\t    l.delivered_quantity * coalesce(k.quantity, 1.0)\t\tAS quantity\n\tFROM order_line_department l\n\tLEFT JOIN item_part k ON l.item_id = k.item_id \n)\t ol\nJOIN order_header_department ohd ON ohd.order_header_department_id = ol.order_header_department_id\nJOIN order_header oh ON ohd.order_header_id = oh.order_header_id\nJOIN event ev ON ol.event_id = ev.event_id\nJOIN item it ON ol.item_id = it.item_id\nLEFT JOIN item ik ON ol.kit_id = ik.item_id\nLEFT JOIN item li ON ol.line_item = li.item_id\nJOIN department dp ON ohd.department_id = dp.department_id\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n\t\t<orderBy>ol.event_id, ol.event_date, dp.sorting, it.description</orderBy>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n\t\t\t<condition code="event_id" description="Event" type="int">ol.event_id</condition>\n       \t\t<condition code="event_description" description="Event description" type="str">ev.description</condition>\n\t\t\t<condition code="stat_order_date" description="Day" type="date">oh.stat_order_date</condition>\n\t\t\t<condition code="department_id" description="Department" type="int">ohd.department_id</condition>\n\t\t\t<condition code="department_description" description="Department description" type="str">dp.description</condition>\n\t\t\t<condition code="item" description="Item" type="int">ol.item_id</condition>\n\t\t\t<condition code="item_description" description="Item description" type="str">it.description</condition>\n\t\t\t<condition code="inventory_control" description="Stock control" type="bool">it.has_inventory_control</condition>\n\t\t\t<condition code="delivered_control" description="Unload control" type="bool">it.has_delivered_control</condition>\n\t\t\t<condition code="quantity" description="Quantity" type="int">ol.quantity</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset --> \n        <fieldName>event_id</fieldName>\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>start_date</fieldName>\n\t\t<fieldName>end_date</fieldName>\n        <fieldName>stat_order_date</fieldName>\n\t\t<fieldName>order_number</fieldName>\n\t\t<fieldName>order_date</fieldName>\n\t\t<fieldName>order_time</fieldName>\n\t\t<fieldName>department_id</fieldName>\n\t\t<fieldName>department_description</fieldName>\n\t\t<fieldName>dep_sort</fieldName>\n\t\t<fieldName>item_id</fieldName>\n\t\t<fieldName>item_description</fieldName>\n\t\t<fieldName>inventory_control</fieldName>\n\t\t<fieldName>delivered_control</fieldName>\n\t\t<fieldName>kit_description</fieldName>\n\t\t<fieldName>kit_quantity</fieldName>\n\t\t<fieldName>line_item</fieldName>\n\t\t<fieldName>quantity_lunch</fieldName>\n\t\t<fieldName>quantity_dinner</fieldName>\n\t\t<fieldName>quantity</fieldName>\n    </columns>\n    <parameters>\n\t\t<parameter type="list" id="printLevel" default="1" items="1:Event/Department/Item|2:Day/Department/Item|3:Day/Department/Item/Order line">Grouping level</parameter>\n    </parameters>\n\t<execute>\nif report.parameter['printLevel'] == '1':\n\t# remove stat_order_date group\n\treport.groups = [Sort('event_id', False), Sort('dep_sort', False), Sort('item_id', False)]\nelse:\n\treport.groups = [Sort('event_id', False), Sort('stat_order_date', False), Sort('dep_sort', False), Sort('item_id', False)]\n\t</execute>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Company:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="500.0" top="0.0" width="25.0" height="15.0">Date:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">CONSUMPTIONS STATISTICS</label>\n\t\t</band>\n\t\t<band height="20">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Event:</label>\n\t\t\t<field left="50.0" top="0.0" width="270.0" height="20.0">event_description</field>\n\t\t\t<label left="290.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Start date:</label>\n\t\t\t<field left="350.0" top="0.0" width="80.0" height="20.0">start_date</field>\n\t\t\t<label left="440.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">End date:</label>\n\t\t\t<field left="490.0" top="0.0" width="80.0" height="20.0">end_date</field>\n\t\t</band>\n\t\t<band height="15">\n\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] == '1':\n\tband[1].value = 'Whole event'\nelse:\n\tband[1].value = 'Date'\n\t\t\t</execute>\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="5.0" top="3.0" width="110.0" height="15.0" fontWeight="Bold">placeholder_text</label>\n\t\t\t<label left="120.0" top="3.0" width="95.0" height="15.0" fontWeight="Bold">Department</label>\n\t\t\t<label left="220.0" top="3.0" width="160.0" height="15.0" fontWeight="Bold">Item</label>\n\t\t\t<line x1="115.0" y1="0.0" x2="115.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="215.0" y1="0.0" x2="215.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="455.0" y1="0.0" x2="455.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="490.0" y1="0.0" x2="490.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="525.0" y1="0.0" x2="525.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="450.0" top="3.0" width="35.0" height="15.0" fontWeight="Normal" textAlign="AlignRight">LQ</label>\n\t\t\t<label left="485.0" top="3.0" width="35.0" height="15.0" fontWeight="Normal" textAlign="AlignRight">DQ</label>\n\t\t\t<label left="520.0" top="3.0" width="35.0" height="15.0" fontWeight="Normal" textAlign="AlignRight">TQ</label>\n\t\t</band>\n\t\t<band height="15">\n\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] == '3':\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<rectangle left="20.0" top="0.0" width="195.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="65.0" y1="0.0" x2="65.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="95.0" y1="0.0" x2="95.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="25.0" top="2.0" width="35.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Order n.</label>\n\t\t\t<label left="60.0" top="2.0" width="30.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Time</label>\n\t\t\t<label left="100.0" top="2.0" width="150.0" height="15.0" fontWeight="Bold">Order item</label>\n\t\t</band>\n\t\t<band height="5"><!-- only for space -->\n\t\t</band>\n    </pageHeader>\n\t<groups>\n\t\t<!-- groups are nested -->\n        <group field="event_id" reverse="False">\n\t\t</group>\n\t\t<group field="stat_order_date" reverse="False">\n\t\t</group>\n\t\t<group field="dep_sort" reverse="False">\n\t\t</group>\n\t\t<group field="item_id" reverse="False">\n\t\t\t<groupFooter>\n\t\t\t\t<band height="12.0" canGrow="True">\n\t\t\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] == '1':\n\tband[1].isVisible = False\t\t\t# hide random date for event statistics\n\t#band[2].isVisible = True\t\t\t\t# show label 'whole event'\nelse:\n\tband[1].isVisible = True\t\t\t\t# hide random date for event statistics\n\t#band[2].isVisible = False\t\t\t# show label 'whole event'\n\n\nif report.parameter['printLevel'] == '3':\n\tband[0].isVisible = True\t\t\t\t# rectangle\n\tband[1].suppressRepeated = False\t\t# date\n\tband[4].isVisible = True \t\t\t# label total\nelse:\n\tband[0].isVisible = False\t\t\t# rectangle\n\tband[1].suppressRepeated = True\t\t# date\n\tband[4].isVisible = False \t\t\t# label total\n\t\t\t\t\t</execute>\n\t\t\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="12.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<field left="5.0" top="1.0" width="110.0" height="10.0" format="dd/MM/yyyy dddd" suppressRepeated="True">stat_order_date</field>\n\t\t\t\t\t<field left="120.0" top="1.0" width="95.0" height="10.0" suppressRepeated="True">department_description</field>\n\t\t\t\t\t<field left="220.0" top="1.0" width="160.0" height="10.0">item_description</field>\n\t\t\t\t\t<label left="400.0" top="1.0" width="150.0" height="15.0" fontWeight="Bold">Total</label>\n\t\t\t\t\t<summary function="sum" left="450.0" top="1.0" width="35.0" height="12.0" textAlign="AlignRight" fontWeight="Normal" format="quantity">quantity_lunch</summary>\n\t\t\t\t\t<summary function="sum" left="485.0" top="1.0" width="35.0" height="12.0" textAlign="AlignRight" fontWeight="Normal" format="quantity">quantity_dinner</summary>\n\t\t\t\t\t<summary function="sum" left="520.0" top="1.0" width="35.0" height="12.0" textAlign="AlignRight" fontWeight="Bold" format="quantity">quantity</summary>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n    </groups>\n    <details>\n        <band height="12.0" canGrow="True">\n\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] == '3':\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<field left="25.0" top="0" width="30.0" height="10.0" textAlign="AlignRight">order_number</field>\n\t\t\t<field left="60.0" top="0" width="30.0" height="10.0" textAlign="AlignRight" format="hh:mm">order_time</field>\n\t\t\t<field left="100.0" top="0" width="150.0" height="10.0" textAlign="AlignLeft">line_item</field>\n\t\t\t<field left="220.0" top="0" width="150.0" height="10.0" textAlign="AlignLeft">item_description</field>\n\t\t\t<field left="450.0" top="0" width="35.0" height="10.0" textAlign="AlignRight" format="quantity">quantity_lunch</field>\n\t\t\t<field left="485.0" top="0" width="35.0" height="10.0" textAlign="AlignRight" format="quantity">quantity_dinner</field>\n\t\t\t<field left="520.0" top="0" width="35.0" height="10.0" textAlign="AlignRight" format="quantity" fontWeight="Bold">quantity</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="50.0">\n\t\t\t<line x1="0.0" y1="5.0" x2="215.0" y2="5.0" lineWidth="0.5"/>\n\t\t\t<label left="5.0" top="10.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">LQ = Lunch quantity</label>\n\t\t\t<label left="5.0" top="20.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">DQ = Dinner quantity</label>\n\t\t\t<label left="5.0" top="30.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">TQ = Total quantity</label>\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="35.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Page:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.57+01	system	2026-12-07 21:05:05.57+01	system	0	50	D	statistics_consumption	it_IT	STATISTICS	Statistica dei consumi	<report version="1.0" printMethod="DRIVER">\n    <options>\n        <documentName type="str">Statistica sui consumi</documentName>\n\t\t<lang type="str">IT</lang>\n        <orientation type="str">Portrait</orientation>\n        <unit type="str">Point</unit>\n        <pageSize type="str">A4</pageSize>\n        <topMargin type="float">10.0</topMargin>\n        <bottomMargin type="float">10.0</bottomMargin>\n        <leftMargin type="float">10.0</leftMargin>\n        <rightMargin type="float">10.0</rightMargin>\n        <fontFamily type="str">Arial</fontFamily>\n        <fontSize type="int">7</fontSize>\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tol.event_id\t\t\t\t\tAS event_id, \n\tev.description \t\t\t\tAS event_description,\n\tev.start_date\t\t\t\tAS start_date,\n\tev.end_date\t\t\t\t\tAS end_date,\n    ol.event_date\t\t\t\tAS stat_order_date,\n\toh.order_number\t\t\t\tAS order_number,\n\toh.order_date\t\t\t\tAS order_date,\n\toh.order_time\t\t\t\tAS order_time,\n\tohd.department_id\t\t\tAS department_id,\n    dp.description \t\t\t\tAS department_description,\n\tdp.sorting\t\t\t\t\tAS dep_sort,\n\tol.item_id\t\t\t\t\tAS item_id,\n    it.description \t\t\t\tAS item_description,\n\tit.has_inventory_control\t\tAS inventory_control,\n\tit.has_delivered_control \tAS delivered_control,\n\tik.description\t\t\t\tAS kit_description,\n\tol.kit_quantity\t\t\t\tAS kit_quantity,\n\tli.description\t\t\t\tAS line_item,\n\tol.quantity_lunch\t\t\tAS quantity_lunch,\n\tol.quantity_dinner\t\t\tAS quantity_dinner,\n\tol.quantity\t\t\t\t\tAS quantity\nFROM (\n\tSELECT\n\t\tl.order_line_department_id \t\tAS order_line_id,\n\t\tl.order_header_Department_id\t\tAS order_header_Department_id,\n\t\tl.event_id\t\t\t\t\t\tAS event_id,\n\t\tl.event_date\t\t\t\t\t\tAS event_date,\n\t\tcoalesce(k.part_id, l.item_id)\tAS item_id,\n\t\tk.item_id\t\t\t\t\t\tAS kit_id,\n\t\tk.quantity\t\t\t\t\t\tAS kit_quantity,\n\t\tl.item_id\t\t\t\t\t\tAS line_item,\n\t\tCASE \n\t\t\tWHEN l.day_part = 'L' THEN l.delivered_quantity * coalesce(k.quantity, 1.0)\n\t\t\tELSE 0.0\n\t\tEND\t\t\t\t\t\t\t\tAS quantity_lunch,\n\t\tCASE \n\t\t\tWHEN l.day_part = 'D' THEN l.delivered_quantity * coalesce(k.quantity, 1.0)\n\t\t\tELSE 0.0\n\t\tEND\t\t\t\t\t\t\t\tAS quantity_dinner,\n\t    l.delivered_quantity * coalesce(k.quantity, 1.0)\t\tAS quantity\n\tFROM order_line_department l\n\tLEFT JOIN item_part k ON l.item_id = k.item_id \n)\t ol\nJOIN order_header_department ohd ON ohd.order_header_department_id = ol.order_header_department_id\nJOIN order_header oh ON ohd.order_header_id = oh.order_header_id\nJOIN event ev ON ol.event_id = ev.event_id\nJOIN item it ON ol.item_id = it.item_id\nLEFT JOIN item ik ON ol.kit_id = ik.item_id\nLEFT JOIN item li ON ol.line_item = li.item_id\nJOIN department dp ON ohd.department_id = dp.department_id\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n\t\t<orderBy>ol.event_id, ol.event_date, dp.sorting, it.description</orderBy>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n\t\t\t<condition code="event_id" description="Evento" type="int">ol.event_id</condition>\n       \t\t<condition code="event_description" description="Descrizione evento" type="str">ev.description</condition>\n\t\t\t<condition code="stat_order_date" description="Giorno" type="date">oh.stat_order_date</condition>\n\t\t\t<condition code="department_id" description="Reparto" type="int">ohd.department_id</condition>\n\t\t\t<condition code="department_description" description="Descrizione reparto" type="str">dp.description</condition>\n\t\t\t<condition code="item" description="Articolo" type="int">ol.item_id</condition>\n\t\t\t<condition code="item_description" description="Descrizione articolo" type="str">it.description</condition>\n\t\t\t<condition code="inventory_control" description="Controllo scorte" type="bool">it.has_inventory_control</condition>\n\t\t\t<condition code="delivered_control" description="Controllo consegnato" type="bool">it.has_delivered_control</condition>\n\t\t\t<condition code="quantity" description="Quantità" type="int">ol.quantity</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset --> \n        <fieldName>event_id</fieldName>\n\t\t<fieldName>event_description</fieldName>\n\t\t<fieldName>start_date</fieldName>\n\t\t<fieldName>end_date</fieldName>\n        <fieldName>stat_order_date</fieldName>\n\t\t<fieldName>order_number</fieldName>\n\t\t<fieldName>order_date</fieldName>\n\t\t<fieldName>order_time</fieldName>\n\t\t<fieldName>department_id</fieldName>\n\t\t<fieldName>department_description</fieldName>\n\t\t<fieldName>dep_sort</fieldName>\n\t\t<fieldName>item_id</fieldName>\n\t\t<fieldName>item_description</fieldName>\n\t\t<fieldName>inventory_control</fieldName>\n\t\t<fieldName>delivered_control</fieldName>\n\t\t<fieldName>kit_description</fieldName>\n\t\t<fieldName>kit_quantity</fieldName>\n\t\t<fieldName>line_item</fieldName>\n\t\t<fieldName>quantity_lunch</fieldName>\n\t\t<fieldName>quantity_dinner</fieldName>\n\t\t<fieldName>quantity</fieldName>\n    </columns>\n    <parameters>\n\t\t<parameter type="list" id="printLevel" default="1" items="1:Evento/Reparto/Articolo|2:Giorno/Reparto/Articolo|3:Giorno/Reparto/Articolo/Riga ordine">Grouping level</parameter>\n    </parameters>\n\t<execute>\nif report.parameter['printLevel'] == '1':\n\t# remove stat_order_date group\n\treport.groups = [Sort('event_id', False), Sort('dep_sort', False), Sort('item_id', False)]\nelse:\n\treport.groups = [Sort('event_id', False), Sort('stat_order_date', False), Sort('dep_sort', False), Sort('item_id', False)]\n\t</execute>\n    <pageHeader>\n        <band height="50.0">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="15.0">Azienda:</label>\n\t\t\t<special left="50.0" top="0.0" width="465.0" height="15.0">companyDescription</special>\n\t\t\t<label left="500.0" top="0.0" width="25.0" height="15.0">Data:</label>\n\t\t\t<special left="525.0" top="0.0" width="35.0" height="15.0" textAlign="AlignRight">printDate</special>\n\t\t\t<rectangle left="0.0" top="15.0" width="560.0" height="20.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="36.0" x2="561.0" y2="36.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="18.0" x2="561.0" y2="37.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<label left="0.0" top="18.0" width="550.0" height="15.0" color="black" fontWeight="Bold" fontItalic="True" fontSize="10" textAlign="AlignHCenter">STATISTICA DEI CONSUMI</label>\n\t\t</band>\n\t\t<band height="20">\n\t\t\t<label left="0.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Evento:</label>\n\t\t\t<field left="50.0" top="0.0" width="270.0" height="20.0">event_description</field>\n\t\t\t<label left="290.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Data inizio:</label>\n\t\t\t<field left="350.0" top="0.0" width="80.0" height="20.0">start_date</field>\n\t\t\t<label left="440.0" top="0.0" width="50.0" height="20.0" fontWeight="Bold">Data fine:</label>\n\t\t\t<field left="490.0" top="0.0" width="80.0" height="20.0">end_date</field>\n\t\t</band>\n\t\t<band height="15">\n\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] == '1':\n\tband[1].value = 'Evento intero'\nelse:\n\tband[1].value = 'Data'\n\t\t\t</execute>\n\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="5.0" top="3.0" width="110.0" height="15.0" fontWeight="Bold">replaced text</label>\n\t\t\t<label left="120.0" top="3.0" width="95.0" height="15.0" fontWeight="Bold">Reparto</label>\n\t\t\t<label left="220.0" top="3.0" width="160.0" height="15.0" fontWeight="Bold">Articolo</label>\n\t\t\t<line x1="115.0" y1="0.0" x2="115.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="215.0" y1="0.0" x2="215.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="455.0" y1="0.0" x2="455.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="490.0" y1="0.0" x2="490.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="525.0" y1="0.0" x2="525.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="450.0" top="3.0" width="35.0" height="15.0" fontWeight="Normal" textAlign="AlignRight">QP</label>\n\t\t\t<label left="485.0" top="3.0" width="35.0" height="15.0" fontWeight="Normal" textAlign="AlignRight">QC</label>\n\t\t\t<label left="520.0" top="3.0" width="35.0" height="15.0" fontWeight="Normal" textAlign="AlignRight">QT</label>\n\t\t</band>\n\t\t<band height="15">\n\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] == '3':\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<rectangle left="20.0" top="0.0" width="195.0" height="15.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="65.0" y1="0.0" x2="65.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<line x1="95.0" y1="0.0" x2="95.0" y2="15.0" lineWidth="0.5" style="SolidLine"/>\n\t\t\t<label left="25.0" top="2.0" width="35.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Ordine</label>\n\t\t\t<label left="60.0" top="2.0" width="30.0" height="15.0" fontWeight="Bold" textAlign="AlignRight">Ora</label>\n\t\t\t<label left="100.0" top="2.0" width="150.0" height="15.0" fontWeight="Bold">Articolo ordinato</label>\n\t\t</band>\n\t\t<band height="5"><!-- only for space -->\n\t\t</band>\n    </pageHeader>\n\t<groups>\n\t\t<!-- groups are nested -->\n        <group field="event_id" reverse="False">\n\t\t</group>\n\t\t<group field="stat_order_date" reverse="False">\n\t\t</group>\n\t\t<group field="dep_sort" reverse="False">\n\t\t</group>\n\t\t<group field="item_id" reverse="False">\n\t\t\t<groupFooter>\n\t\t\t\t<band height="12.0" canGrow="True">\n\t\t\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] == '1':\n\tband[1].isVisible = False\t\t\t# hide random date for event statistics\nelse:\n\tband[1].isVisible = True\t\t\t\t# hide random date for event statistics\n\nif report.parameter['printLevel'] == '3':\n\tband[0].isVisible = True\t\t\t\t# rectangle\n\tband[1].suppressRepeated = False\t\t# date\n\tband[4].isVisible = True \t\t\t# label total\nelse:\n\tband[0].isVisible = False\t\t\t# rectangle\n\tband[1].suppressRepeated = True\t\t# date\n\tband[4].isVisible = False \t\t\t# label total\n\t\t\t\t\t</execute>\n\t\t\t\t\t<rectangle left="0.0" top="0.0" width="560.0" height="12.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t\t\t<field left="5.0" top="1.0" width="110.0" height="10.0" format="dd/MM/yyyy dddd" suppressRepeated="True">stat_order_date</field>\n\t\t\t\t\t<field left="120.0" top="1.0" width="95.0" height="10.0" suppressRepeated="True">department_description</field>\n\t\t\t\t\t<field left="220.0" top="1.0" width="160.0" height="10.0">item_description</field>\n\t\t\t\t\t<label left="400.0" top="1.0" width="150.0" height="15.0" fontWeight="Bold">Totale</label>\n\t\t\t\t\t<summary function="sum" left="450.0" top="1.0" width="35.0" height="12.0" textAlign="AlignRight" fontWeight="Normal" format="quantity">quantity_lunch</summary>\n\t\t\t\t\t<summary function="sum" left="485.0" top="1.0" width="35.0" height="12.0" textAlign="AlignRight" fontWeight="Normal" format="quantity">quantity_dinner</summary>\n\t\t\t\t\t<summary function="sum" left="520.0" top="1.0" width="35.0" height="12.0" textAlign="AlignRight" fontWeight="Bold" format="quantity">quantity</summary>\n\t\t\t\t</band>\n\t\t\t</groupFooter>\n\t\t</group>\n    </groups>\n    <details>\n        <band height="12.0" canGrow="True">\n\t\t\t<execute trigger="Before">\nif report.parameter['printLevel'] == '3':\n\tband.isVisible = True\nelse:\n\tband.isVisible = False\n\t\t\t</execute>\n\t\t\t<field left="25.0" top="0" width="30.0" height="10.0" textAlign="AlignRight">order_number</field>\n\t\t\t<field left="60.0" top="0" width="30.0" height="10.0" textAlign="AlignRight" format="hh:mm">order_time</field>\n\t\t\t<field left="100.0" top="0" width="150.0" height="10.0" textAlign="AlignLeft">line_item</field>\n\t\t\t<field left="220.0" top="0" width="150.0" height="10.0" textAlign="AlignLeft">item_description</field>\n\t\t\t<field left="450.0" top="0" width="35.0" height="10.0" textAlign="AlignRight" format="quantity">quantity_lunch</field>\n\t\t\t<field left="485.0" top="0" width="35.0" height="10.0" textAlign="AlignRight" format="quantity">quantity_dinner</field>\n\t\t\t<field left="520.0" top="0" width="35.0" height="10.0" textAlign="AlignRight" format="quantity" fontWeight="Bold">quantity</field>\n        </band>\n    </details>\n\t<reportFooter>\n\t\t<band height="50.0">\n\t\t\t<line x1="0.0" y1="5.0" x2="215.0" y2="5.0" lineWidth="0.5"/>\n\t\t\t<label left="5.0" top="10.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">QP = Quantità a pranzo</label>\n\t\t\t<label left="5.0" top="20.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">QC = Quantità a cena</label>\n\t\t\t<label left="5.0" top="30.0" width="160.0" height="10.0" fontItalic="True" fontSize="6">QT = Quantità totale</label>\n\t\t</band>\n\t</reportFooter>\n    <pageFooter>\n        <band height="35.0">\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="0.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="3.0" y1="18.0" x2="66.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="66.0" y1="3.0" x2="66.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="1.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True"  textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="0.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n\t\t\t<!-- Page number -->\n\t\t\t<rectangle left="80.0" top="0.0" width="400.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<label left="235.0" top="3.0" width="40.0" height="17.0">Pagina:</label>\n\t\t\t<special left="275.0" top="3.0" width="35.0" height="17.0" textAlign="AlignLeft">pageNumber</special>\n\t\t\t<!-- Application Name and reference -->\n\t\t\t<rectangle left="495.0" top="0.0" width="65.0" height="17.0" lineWidth="0.5" xRadius="0.0" yRadius="0.0"/>\n\t\t\t<line x1="498.0" y1="18.0" x2="561.0" y2="18.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<line x1="561.0" y1="3.0" x2="561.0" y2="19.0" lineWidth="2.0" style="SolidLine"/>\n\t\t\t<special left="495.0" top="0.5" width="65.0" height="17.0" color="grey" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="494.5" top="0.0" width="65.0" height="17.0" color="black" fontWeight="ExtraBold" fontItalic="True" textAlign="AlignHCenter">appName</special>\n\t\t\t<special left="495.0" top="11.0" width="65.0" height="17.0" fontSize="4" textAlign="AlignHCenter">appEmail</special>\n        </band>\n    </pageFooter>\n</report>	f
2026-12-07 21:05:05.573+01	system	2026-12-07 21:05:05.573+01	system	0	51	E	escpos_order_report_customer_copy	en_US	ORDER_CUSTOMER	Order report ESC/POS customer copy	<report version="1.0" print_method="ESC/POS">\n    <options>\n\t\t<document_name type="str">Order report ESC/POS customer copy</document_name>\n\t\t<lang type="str">EN</lang>\n        <printer_profile type="str">TM-T20II</printer_profile>\n        <charcode type="str">AUTO</charcode>\n        <font type="str">a</font> <!-- Font A -->\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\tev.image,\n\toh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name,\n\toh.total_amount,\n\toh.discount,\n\toh.total_amount - oh.discount AS amount_due,\n\toh.cash,\n\toh.change,\n\tdp.sorting,\n\tit.sorting,\n\tit.customer_description || ' ' || coalesce(ol.variants, ''),\n\tol.quantity,\n\tol.price,\n\tol.amount\nFROM company.order_header oh\nJOIN company.order_line ol ON oh.order_header_id = ol.order_header_id\nJOIN company.event ev ON oh.event_id = ev.event_id\nJOIN company.item it ON ol.item_id = it.item_id\nJOIN company.department dp ON it.department_id = dp.department_id\n\t\t</select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Order Id" type="int">oh.order_header_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n        <field_name>event_description</field_name>\n\t\t<field_name>event_image</field_name>\n\t\t<field_name>order_id</field_name>\n\t\t<field_name>order_number</field_name>\n        <field_name>order_date</field_name>\n        <field_name>order_time</field_name>\n        <field_name>user</field_name>\n\t\t<field_name>cash_desk</field_name>\n\t\t<field_name>delivery</field_name>\n        <field_name>table_number</field_name>\n        <field_name>covers</field_name>\n\t\t<field_name>customer_name</field_name>\n\t\t<field_name>total_amount</field_name>\n        <field_name>discount</field_name>\n\t\t<field_name>amount_due</field_name>\n        <field_name>cash</field_name>\n\t\t<field_name>change</field_name>\n\t\t<field_name>department_sorting</field_name>\n\t\t<field_name>item_sorting</field_name>\n        <field_name>item</field_name>\n        <field_name>quantity</field_name>\n        <field_name>price</field_name>\n\t\t<field_name>amount</field_name>\n    </columns>\n    <parameters>\n    </parameters>\n    <header>\n    </header>\n    <groups>\n        <group field="order_id" reverse="false">\n            <group_header>\n                <band>\n\t\t\t\t\t<execute trigger="before">\n# set table/covers/name base on delivery type\nif record['delivery'] == 'T':\n\tband[3].is_visible = True\n\tband[4].is_visible = False\nelse:\n\tband[3].is_visible = False\n\tband[4].is_visible = True\n            \t\t</execute>\n                    <row>\n                        <special width="48" font="a" align="center" double_height="true">event_description</special>\n                    </row>\n                    <row>\n                        <label width="7">Order:</label>\n                        <field width="8">order_number</field>\n                        <label width="9">Date:</label>\n                        <field width="10">order_date</field>\n                        <label width="6">Time:</label>\n                        <field width="8">order_time</field> <!-- total 48 chaars -->\n                    </row>\n\t\t\t\t\t<row> <!-- cashdesk user -->\n\t\t\t\t\t\t<label width="8">Till:</label>\n\t\t\t\t\t\t<field width="9">cash_desk</field>\n\t\t\t\t\t\t<label width="9">User:</label>\n\t\t\t\t\t\t<field width="22">user</field> <!-- total 48 chaars -->\n\t\t\t\t\t </row>\n\t\t\t\t\t<row> <!-- table -->\n                        <label width="8">Table:</label>\n                        <field width="9" align="left">table_number</field> <!-- total 48 chaars -->\n\t\t\t\t\t\t <label width="9">Covers:</label>\n                        <field width="22" align="left">covers</field> <!-- total 48 chaars -->\n                    </row>\n\t\t\t\t\t<row> <!-- takeaway -->\n                        <label width="24" align="center" double_width="true">TAKE-AWAY</label>\n                    </row>\n\t\t\t\t\t<row>\n                        <label width="8">Name:</label>\n                        <field width="40" align="left">customer_name</field> <!-- total 48 chaars -->\n                    </row>\n\t\t\t\t\t<feed count="1"/>\n                    <row>\n                        <label width="25" align="left" bold="true">ITEM</label>\n                        <label width="5" align="right" bold="true">Q.TY</label>\n                        <label width="8" align="right" bold="true">PRICE</label>\n                        <label width="10" align="right" bold="true">AMOUNT</label> <!-- total 48 chars-->\n                    </row>\n                    <line width="max"/>\n                </band>\n            </group_header>\n            <group_footer>\n                <band>\n                    <execute trigger="before">\n# print total or total/discount/amount due\nif record['discount'] == 0.0:\n\tband[2].is_visible = False\n\tband[3].is_visible = False\nelse:\n\tband[2].is_visible = True\n\tband[3].is_visible = True\n\t\t\t\t\t</execute>\n                    <line width="17" align="right"/>\n                    <row>\n                        <label width="38" align="right" bold="true">TOTAL:</label>\n                        <field width="10" align="right" bold="true" format="currency">total_amount</field>\n                    </row>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="38" align="right" bold="true">Discount:</label>\n\t\t\t\t\t\t<field width="10" align="right" bold="true" format="currency">discount</field>\n\t\t\t\t\t</row>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="38" align="right" bold="true">Amount due:</label>\n\t\t\t\t\t\t<field width="10" align="right" bold="true" format="currency">amount_due</field>\n\t\t\t\t\t</row>\n                    <feed/>\n                    <row>\n                        <label width="48" align="center" font="a">THANKS AND GOODBYE</label>\n                    </row>\n\t\t\t\t\t<feed count="2"/>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="64" align="center" font="b">pySagra - info@paolodestefani.it</label>\n\t\t\t\t\t</row>\n\t\t\t\t\t<cut/>\n                </band>\n            </group_footer>\n        </group>\n\t\t<group field="department_sorting" reverse="false">\n\t\t\t<group_footer>\n\t\t\t\t<band><feed/></band> <!-- empty line between departments-->\n\t\t\t</group_footer>\n\t\t</group>\n\t\t<group field="item_sorting" reverse="false"></group>\n    </groups>\n    <details>\n        <band is_visible="true">\n            <row>\n                <field width="25" align="left">item</field>\n                <field width="5" align="right" format="quantity">quantity</field>\n                <field width="8" align="right" format="price">price</field>\n                <field width="10" align="right" format="amount">amount</field> <!-- total 48 chars-->\n            </row>\n        </band>\n    </details>\n</report>	f
2026-12-07 21:05:05.575+01	system	2026-12-07 21:05:05.575+01	system	0	52	E	escpos_order_report_customer_copy	it_IT	ORDER_CUSTOMER	Stampa Ordine ESC/POS Copia Cliente	<report version="1.0" print_method="ESC/POS">\n    <options>\n\t\t<document_name type="str">Stampa ordine ESC/POS copia cliente</document_name>\n\t\t<lang type="str">IT</lang>\n        <printer_profile type="str">TM-T20II</printer_profile>\n        <charcode type="str">AUTO</charcode>\n        <font type="str">a</font> <!-- Font A -->\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\tev.image,\n\toh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name,\n\toh.total_amount,\n\toh.discount,\n\toh.total_amount - oh.discount AS amount_due,\n\toh.cash,\n\toh.change,\n\tdp.sorting,\n\tit.sorting,\n\tit.customer_description || ' ' || coalesce(ol.variants, ''),\n\tol.quantity,\n\tol.price,\n\tol.amount\nFROM company.order_header oh\nJOIN company.order_line ol ON oh.order_header_id = ol.order_header_id\nJOIN company.event ev ON oh.event_id = ev.event_id\nJOIN company.item it ON ol.item_id = it.item_id\nJOIN company.department dp ON it.department_id = dp.department_id\n\t\t</select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Id Ordine" type="int">oh.order_header_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n        <field_name>event_description</field_name>\n\t\t<field_name>event_image</field_name>\n\t\t<field_name>order_id</field_name>\n\t\t<field_name>order_number</field_name>\n        <field_name>order_date</field_name>\n        <field_name>order_time</field_name>\n        <field_name>user</field_name>\n\t\t<field_name>cash_desk</field_name>\n\t\t<field_name>delivery</field_name>\n        <field_name>table_number</field_name>\n        <field_name>covers</field_name>\n\t\t<field_name>customer_name</field_name>\n\t\t<field_name>total_amount</field_name>\n        <field_name>discount</field_name>\n\t\t<field_name>amount_due</field_name>\n        <field_name>cash</field_name>\n\t\t<field_name>change</field_name>\n\t\t<field_name>department_sorting</field_name>\n\t\t<field_name>item_sorting</field_name>\n        <field_name>item</field_name>\n        <field_name>quantity</field_name>\n        <field_name>price</field_name>\n\t\t<field_name>amount</field_name>\n    </columns>\n    <parameters>\n    </parameters>\n    <header>\n    </header>\n    <groups>\n        <group field="order_id" reverse="false">\n            <group_header>\n                <band>\n\t\t\t\t\t<execute trigger="before">\n# set table/covers/name base on delivery type\nif record['delivery'] == 'T':\n\tband[3].is_visible = True\n\tband[4].is_visible = False\nelse:\n\tband[3].is_visible = False\n\tband[4].is_visible = True\n            \t\t</execute>\n                    <row>\n                        <special width="48" font="a" align="center" double_height="true">event_description</special>\n                    </row>\n                    <row>\n                        <label width="8">Ordine:</label>\n                        <field width="9">order_number</field>\n                        <label width="9">Data:</label>\n                        <field width="11">order_date</field>\n                        <label width="5">Ora:</label>\n                        <field width="6">order_time</field> <!-- total 48 chaars -->\n                    </row>\n\t\t\t\t\t<row> <!-- cashdesk user -->\n\t\t\t\t\t\t<label width="8">Cassa:</label>\n\t\t\t\t\t\t<field width="9">cash_desk</field>\n\t\t\t\t\t\t<label width="9">Utente:</label>\n\t\t\t\t\t\t<field width="22">user</field> <!-- total 48 chaars -->\n\t\t\t\t\t </row>\n\t\t\t\t\t<row> <!-- table -->\n                        <label width="8">Tavolo:</label>\n                        <field width="9" align="left">table_number</field> <!-- total 48 chaars -->\n\t\t\t\t\t\t <label width="9">Coperti:</label>\n                        <field width="22" align="left">covers</field> <!-- total 48 chaars -->\n                    </row>\n\t\t\t\t\t<row> <!-- takeaway -->\n                        <label width="24" align="center" double_width="true">ASPORTO</label>\n                    </row>\n\t\t\t\t\t<row>\n                        <label width="8">Nome:</label>\n                        <field width="40" align="left">customer_name</field> <!-- total 48 chaars -->\n                    </row>\n\t\t\t\t\t<feed count="1"/>\n                    <row>\n                        <label width="25" align="left" bold="true">ARTICOLO</label>\n                        <label width="5" align="right" bold="true">Q.TA'</label>\n                        <label width="8" align="right" bold="true">PREZZO</label>\n                        <label width="10" align="right" bold="true">IMPORTO</label> <!-- total 48 chars-->\n                    </row>\n                    <line width="max"/>\n                </band>\n            </group_header>\n            <group_footer>\n                <band>\n\t\t\t\t\t<execute trigger="before">\n# print total or total/discount/amount due\nif record['discount'] == 0.0:\n\tband[2].is_visible = False\n\tband[3].is_visible = False\nelse:\n\tband[2].is_visible = True\n\tband[3].is_visible = True\n\t\t\t\t\t</execute>\n                    <line width="17" align="right"/>\n                    <row>\n                        <label width="38" align="right" bold="true">TOTALE:</label>\n                        <field width="10" align="right" bold="true" format="currency">total_amount</field>\n                    </row>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="38" align="right" bold="true">Sconto:</label>\n\t\t\t\t\t\t<field width="10" align="right" bold="true" format="currency">discount</field>\n\t\t\t\t\t</row>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="38" align="right" bold="true">Importo dovuto:</label>\n\t\t\t\t\t\t<field width="10" align="right" bold="true" format="currency">amount_due</field>\n\t\t\t\t\t</row>\n                    <feed/>\n                    <row>\n                        <label width="48" align="center" font="a">GRAZIE E ARRIVEDERCI</label>\n                    </row>\n                    <feed count="2"/>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="64" align="center" font="b">pySagra - info@paolodestefani.it</label>\n\t\t\t\t\t</row>\n\t\t\t\t\t<cut/>\n                </band>\n            </group_footer>\n        </group>\n\t\t<group field="department_sorting" reverse="false">\n\t\t\t<group_footer>\n\t\t\t\t<band><feed/></band> <!-- empty line between departments-->\n\t\t\t</group_footer>\n\t\t</group>\n\t\t<group field="item_sorting" reverse="false"></group>\n    </groups>\n    <details>\n        <band is_visible="true">\n            <row>\n                <field width="25" align="left">item</field>\n                <field width="5" align="right" format="quantity">quantity</field>\n                <field width="8" align="right" format="price">price</field>\n                <field width="10" align="right" format="amount">amount</field> <!-- total 48 chars-->\n            </row>\n        </band>\n    </details>\n</report>	f
2026-12-07 21:05:05.577+01	system	2026-12-07 21:05:05.577+01	system	0	53	E	escpos_order_report_department_copy	en_US	ORDER_DEPARTMENT	Order report ESC/POS department copy	<report version="1.0" print_method="ESC/POS">\n    <options>\n\t\t<document_name type="str">Order report ESC/POS department copy</document_name>\n\t\t<lang type="str">EN</lang>\n        <printer_profile type="str">TM-T20II</printer_profile>\n        <charcode type="str">AUTO</charcode>\n        <font type="str">a</font> <!-- Font A -->\n    </options>\n\t<query>\n     <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\tohd.order_header_department_id AS order_header_department_id,\n    oh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\tohd.department_id,\n\tdep.description,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name,\n\tohd.barcode,\n\tohd.note,\n    ohd.other_departments,\n\tit.description || ' ' || coalesce(olid.variants, ''),\n\tolid.quantity\nFROM order_header_department ohd\nJOIN order_header oh ON ohd.order_header_id = oh.order_header_id\nJOIN event ev ON oh.event_id = ev.event_id\nJOIN order_line_department olid ON ohd.order_header_department_id = olid.order_header_department_id\nJOIN department dep ON ohd.department_id = dep.department_id\nJOIN item it ON olid.item_id = it.item_id\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Order Id" type="int">oh.order_header_id</condition>\n\t\t\t<condition code="department_id" description="Department Id" type="int">ohd.department_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n\t\t<field_name>event_description</field_name>\n\t\t<field_name>order_header_department_id</field_name>\n\t\t<field_name>order_header_id</field_name>\n        <field_name>order_number</field_name>\n        <field_name>order_date</field_name>\n        <field_name>order_time</field_name>\n        <field_name>user</field_name>\n\t\t<field_name>cash_desk</field_name>\n        <field_name>delivery</field_name>\n\t\t<field_name>department_id</field_name>\n\t\t<field_name>department_description</field_name>\n\t\t<field_name>table_number</field_name>\n        <field_name>covers</field_name>\n\t\t<field_name>customer_name</field_name>\n\t\t<field_name>barcode</field_name>\n        <field_name>department_note</field_name>\n\t\t<field_name>other_departments</field_name>\n\t\t<field_name>item</field_name>\n        <field_name>quantity</field_name>\n    </columns>\n    <header>\n    </header>\n    <groups>\n        <!-- groups are nested -->\n        <group field="order_header_id" reverse="False">\n\t\t</group>\n\t\t<group field="order_header_department_id" reverse="False">\n\t\t\t<group_header>\n\t\t\t\t<band>\n\t\t\t\t\t<execute trigger="before">\n# set table/covers/name base on delivery type\nif record['delivery'] == 'T':\n\tband[3].is_visible = True\n\tband[4].is_visible = False\nelse:\n\tband[3].is_visible = False\n\tband[4].is_visible = True\n\n# set other departments if any\nif record['other_departments']:\n\tband[6].is_visible = True\n\tband[7].is_visible = False\nelse:\n\tband[6].is_visible = False\n\tband[7].is_visible = True\n            \t\t</execute>\n                    <row>\n                       <field width="48" font="a" align="center" double_height="true">event_description</field>\n                    </row>\n                    <row>\n                        <label width="8">Order:</label>\n                        <field width="9">order_number</field>\n                        <label width="9">Date:</label>\n                        <field width="11">order_date</field>\n                        <label width="6">Time:</label>\n                        <field width="5">order_time</field> <!-- total 48 chaars -->\n                    </row>\n                    <row>\n\t\t\t\t\t\t<label width="8">Till:</label>\n\t\t\t\t\t\t<field width="9">cash_desk</field>\n\t\t\t\t\t\t<label width="9">User:</label>\n\t\t\t\t\t\t<field width="22">user</field> <!-- total 48 chaars -->\n\t\t\t\t\t </row>\n\t\t\t\t\t<!-- table -->\n                    <row>\n\t\t\t\t\t\t<label width="8">Table:</label>\n\t\t\t\t\t\t<field width="9">table_number</field>\n\t\t\t\t\t\t<label width="9">Covers:</label>\n\t\t\t\t\t\t<field width="4">covers</field> <!-- total 48 chaars -->\n                    </row>\n\t\t\t\t\t<!-- takeaway -->\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="24" align="center" double_width="true">TAKE-AWAY</label>\n                    </row>\n\t\t\t\t\t<!-- name -->\n                    <row>\n\t\t\t\t\t\t<label width="8">Name:</label>\n\t\t\t\t\t\t<field width="40">customer_name</field> <!-- total 48 chaars -->\n                    </row>\n\t\t\t\t\t<!-- other departments -->\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="8">Other:</label>\n                       <field width="40">other_departments</field> <!-- total 48 chaars -->\n                    </row>\n\t\t\t\t\t<!-- no other departments -->\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="48">Other:  Nessuno</label> <!-- total 48 chaars -->\n                    </row>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<field width="48" align="center" double_height="true">department_description</field>\n\t\t\t\t\t</row>\n\t\t\t\t\t<barcode is_visible="true" type="field" barcode_type="CODE128">barcode</barcode>\n\t\t\t\t\t<barcode is_visible="false" type="field" barcode_type="CODE39">barcode</barcode>\n                    <row>\n\t\t\t\t\t\t<label width="6" align="right">Q.TY</label>\n\t\t\t\t\t\t<label width="2" align="left"></label>\n                       <label width="35" align="left">ITEM</label>\n                    </row>\n                    <line width="max"/>\n                </band>\n            </group_header>\n            <group_footer>\n\t\t\t\t<band>\n\t\t\t\t\t<feed/>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<field width="48" align="left">department_note</field>\n\t\t\t\t\t</row>\n\t\t\t\t</band>\n\t\t\t\t<band>\n\t\t\t\t\t<feed count="2"/>\n\t\t\t\t\t<line width="max"/>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="64" align="center" font="b">pySagra - info@paolodestefani.it</label>\n\t\t\t\t\t</row>\n\t\t\t\t\t<cut/>\n                </band>\n            </group_footer>\n        </group>\n    </groups>\n    <details>\n        <band is_visible="true">\n            <row>\n\t\t\t\t<field width="6" align="right" format="quantity">quantity</field>\n\t\t\t\t<label width="2" align="left" bold="true"></label>\n            \t<field width="35" align="left">item</field>\n            </row>\n        </band>\n    </details>\n</report>	f
2026-12-07 21:05:05.579+01	system	2026-12-07 21:05:05.579+01	system	0	54	E	escpos_order_report_department_copy	it_IT	ORDER_DEPARTMENT	Stampa ordine ESC/POS copia reparto	<report version="1.0" print_method="ESC/POS">\n    <options>\n\t\t<document_name type="str">Order report ESC/POS department copy</document_name>\n\t\t<lang type="str">IT</lang>\n        <printer_profile type="str">TM-T20II</printer_profile>\n        <charcode type="str">AUTO</charcode>\n        <font type="str">a</font> <!-- Font A -->\n    </options>\n\t<query>\n     <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\tohd.order_header_department_id AS order_header_department_id,\n    oh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\tohd.department_id,\n\tdep.description,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name,\n\tohd.barcode,\n\tohd.note,\n    ohd.other_departments,\n\tit.description || ' ' || coalesce(olid.variants, ''),\n\tolid.quantity\nFROM order_header_department ohd\nJOIN order_header oh ON ohd.order_header_id = oh.order_header_id\nJOIN event ev ON oh.event_id = ev.event_id\nJOIN order_line_department olid ON ohd.order_header_department_id = olid.order_header_department_id\nJOIN department dep ON ohd.department_id = dep.department_id\nJOIN item it ON olid.item_id = it.item_id\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Id Ordine" type="int">oh.order_header_id</condition>\n\t\t\t<condition code="department_id" description="Id Reparto" type="int">ohd.department_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n\t\t<field_name>event_description</field_name>\n\t\t<field_name>order_header_department_id</field_name>\n\t\t<field_name>order_header_id</field_name>\n        <field_name>order_number</field_name>\n        <field_name>order_date</field_name>\n        <field_name>order_time</field_name>\n        <field_name>user</field_name>\n\t\t<field_name>cash_desk</field_name>\n        <field_name>delivery</field_name>\n\t\t<field_name>department_id</field_name>\n\t\t<field_name>department_description</field_name>\n\t\t<field_name>table_number</field_name>\n        <field_name>covers</field_name>\n\t\t<field_name>customer_name</field_name>\n\t\t<field_name>barcode</field_name>\n        <field_name>department_note</field_name>\n\t\t<field_name>other_departments</field_name>\n\t\t<field_name>item</field_name>\n        <field_name>quantity</field_name>\n    </columns>\n    <header>\n    </header>\n    <groups>\n        <!-- groups are nested -->\n        <group field="order_header_id" reverse="False">\n\t\t</group>\n\t\t<group field="order_header_department_id" reverse="False">\n\t\t\t<group_header>\n\t\t\t\t<band>\n\t\t\t\t\t<execute trigger="before">\n# set table/covers/name base on delivery type\nif record['delivery'] == 'T':\n\tband[3].is_visible = True\n\tband[4].is_visible = False\nelse:\n\tband[3].is_visible = False\n\tband[4].is_visible = True\n\n# set other departments if any\nif record['other_departments']:\n\tband[6].is_visible = True\n\tband[7].is_visible = False\nelse:\n\tband[6].is_visible = False\n\tband[7].is_visible = True\n            \t\t</execute>\n                    <row>\n                       <field width="48" font="a" align="center" double_height="true">event_description</field>\n                    </row>\n                    <row>\n                        <label width="8">Ordine:</label>\n                        <field width="9">order_number</field>\n                        <label width="9">Data:</label>\n                        <field width="11">order_date</field>\n                        <label width="5">Ora:</label>\n                        <field width="6">order_time</field> <!-- total 48 chaars -->\n                    </row>\n                    <row>\n\t\t\t\t\t\t<label width="8">Cassa:</label>\n\t\t\t\t\t\t<field width="9">cash_desk</field>\n\t\t\t\t\t\t<label width="9">Utente:</label>\n\t\t\t\t\t\t<field width="22">user</field> <!-- total 48 chaars -->\n\t\t\t\t\t </row>\n\t\t\t\t\t<!-- table -->\n                    <row>\n\t\t\t\t\t\t<label width="8">Tavolo:</label>\n\t\t\t\t\t\t<field width="9">table_number</field>\n\t\t\t\t\t\t<label width="9">Coperti:</label>\n\t\t\t\t\t\t<field width="4">covers</field> <!-- total 48 chaars -->\n                    </row>\n\t\t\t\t\t<!-- takeaway -->\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="24" align="center" double_width="true">ASPORTO</label>\n                    </row>\n\t\t\t\t\t<!-- name -->\n                    <row>\n\t\t\t\t\t\t<label width="8">Nome:</label>\n\t\t\t\t\t\t<field width="40">customer_name</field> <!-- total 48 chaars -->\n                    </row>\n\t\t\t\t\t<!-- other departments -->\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="8">Altri:</label>\n                       <field width="40">other_departments</field> <!-- total 48 chaars -->\n                    </row>\n\t\t\t\t\t<!-- no other departments -->\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="48">Altri:  Nessuno</label> <!-- total 48 chaars -->\n                    </row>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<field width="48" align="center" double_height="true">department_description</field>\n\t\t\t\t\t</row>\n\t\t\t\t\t<barcode is_visible="true" type="field" barcode_type="CODE128">barcode</barcode>\n\t\t\t\t\t<barcode is_visible="false" type="field" barcode_type="CODE39">barcode</barcode>\n                    <row>\n\t\t\t\t\t\t<label width="6" align="right">Q.TA</label>\n\t\t\t\t\t\t<label width="2" align="left"></label>\n                       <label width="35" align="left">ARTICOLO</label>\n                    </row>\n                    <line width="max"/>\n                </band>\n            </group_header>\n            <group_footer>\n\t\t\t\t<band>\n\t\t\t\t\t<feed/>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<field width="48" align="left">department_note</field>\n\t\t\t\t\t</row>\n\t\t\t\t</band>\n\t\t\t\t<band>\n\t\t\t\t\t<feed count="2"/>\n\t\t\t\t\t<line width="max"/>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="64" align="center" font="b">pySagra - info@paolodestefani.it</label>\n\t\t\t\t\t</row>\n\t\t\t\t\t<cut/>\n\t\t\t\t</band>\n            </group_footer>\n        </group>\n    </groups>\n    <details>\n        <band is_visible="true">\n            <row>\n\t\t\t\t<field width="6" align="right" format="quantity">quantity</field>\n\t\t\t\t<label width="2" align="left" bold="true"></label>\n            \t<field width="35" align="left">item</field>\n            </row>\n        </band>\n    </details>\n</report>	f
2026-12-07 21:05:05.596+01	system	2026-12-07 21:05:05.596+01	system	0	61	E	escpos_ordered_delivered	en_US	ORDERED_DELIVERED	Ordered delivered report ESC/POS	<report version="1.0" print_method="ESC/POS">\n    <options>\n\t\t<document_name type="str">Ordered delivered report ESC/POS</document_name>\n\t\t<lang type="str">EN</lang>\n        <printer_profile type="str">TM-T20II</printer_profile>\n        <charcode type="str">AUTO</charcode>\n        <font type="str">a</font> <!-- Font a = 48 columns Font b = 64 columns -->\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tod.event_id,\n\tev.description,\n    od.event_date,\n    od.day_part AS day_part,\n\tod.event_id::varchar || od.event_date::varchar || od.day_part AS break_on,\n    od.item_id,\n    it.description,\n\tod.ordered,\n    od.delivered\nFROM ordered_delivered od\nJOIN event ev ON od.event_id = ev.event_id\nJOIN item it ON od.item_id = it.item_id AND it.has_delivered_control IS true\n        </select>\n\t\t<where>od.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="event" description="Event" type="int">od.event_id</condition>\n\t\t\t<condition code="event_date" description="Event day" type="date">od.event_date</condition>\n\t\t\t<condition code="day_part" description="Day part" type="str">od.day_part</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n\t\t<field_name>event</field_name>\n\t\t<field_name>event_description</field_name>\n\t\t<field_name>event_date</field_name>\n\t\t<field_name>day_part</field_name>\n\t\t<field_name>break_on</field_name>\n        <field_name>item</field_name>\n        <field_name>item_description</field_name>\n        <field_name>ordered</field_name>\n\t\t<field_name>delivered</field_name>\n    </columns>\n    <parameters>\n    </parameters>\n    <header>\n\t\t <band>\n\t\t\t<row>\n\t\t\t\t<label width="9">Company:</label>\n\t\t\t\t<special width="24">company_description</special>\n\t\t\t\t<label width="6">Date:</label>\n\t\t\t\t<special width="9" align="right">print_date</special>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="48" align="center" double_height="true">ORDERED DELIVERED REPORT</label>\n\t\t\t</row>\n\t\t</band>\n    </header>\n    <groups>\n\t\t<group field="break_on" reverse="false">\n            <group_header>\n\t\t\t\t<band>\n\t\t\t\t\t<execute trigger="before">\n# set day part\nband[1][3].value = 'Lunch' if record['day_part'] == 'L' else 'Dinner'\n            \t\t</execute>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="8">Event:</label>\n\t\t\t\t\t\t<field width="40">event_description</field>\n\t\t\t\t\t</row>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="8">Day:</label>\n\t\t\t\t\t\t<field width="12">event_date</field>\n\t\t\t\t\t\t<label width="5">L/D:</label>\n\t\t\t\t\t\t<label width="23">replaced_text</label>\n\t\t\t\t\t</row>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="24" bold="true">Item</label>\n\t\t\t\t\t\t<label width="12" bold="true" align="right">Ordered</label>\n\t\t\t\t\t\t<label width="12" bold="true" align="right">Delivered</label>\n\t\t\t\t\t</row>\n\t\t\t\t\t<line width="max"/>\n\t\t\t\t</band>\n            </group_header>\n\t\t\t<group_footer>\n\t\t\t\t<band>\n\t\t\t\t\t<line width="max"/>\n\t\t\t\t</band>\n\t\t\t</group_footer>\n\t\t</group>\n    </groups>\n    <details>\n\t\t<band><!-- whole day -->\n\t\t\t<row>\n\t\t\t\t<field width="24">item_description</field>\n\t\t\t\t<field width="12" align="right" format="quantity">ordered</field>\n\t\t\t\t<field width="12" align="right" format="quantity">delivered</field>\n\t\t\t</row>\n\t\t</band>\n    </details>\n\t<footer>\n\t\t<band>\n\t\t\t<feed count="2"/>\n\t\t\t<row>\n\t\t\t\t<label width="64" align="center" font="b">pySagra - info@paolodestefani.it</label>\n\t\t\t</row>\n\t\t\t<cut/>\n\t\t</band>\n\t</footer>\n</report>	f
2026-12-07 21:05:05.582+01	system	2026-12-07 21:05:05.582+01	system	0	55	E	escpos_order_report_cover_copy	en_US	ORDER_COVER	Order report ESC/POS cover copy	<report version="1.0" print_method="ESC/POS">\n    <options>\n\t\t<document_name type="str">Order report ESC/POS cover copy</document_name>\n\t\t<lang type="str">EN</lang>\n        <printer_profile type="str">TM-T20II</printer_profile>\n        <charcode type="str">AUTO</charcode>\n        <font type="str">a</font> <!-- Font A -->\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\tev.image,\n\toh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name,\n\toh.total_amount,\n\toh.discount,\n\toh.total_amount - oh.discount AS amount_due,\n\toh.cash,\n\toh.change,\n\tdp.sorting,\n\tit.sorting,\n\tit.customer_description || ' ' || coalesce(ol.variants, ''),\n\tol.quantity,\n\tol.price,\n\tol.amount\nFROM company.order_header oh\nJOIN company.order_line ol ON oh.order_header_id = ol.order_header_id\nJOIN company.event ev ON oh.event_id = ev.event_id\nJOIN company.item it ON ol.item_id = it.item_id\nJOIN company.department dp ON it.department_id = dp.department_id\n\t\t</select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Order Id" type="int">oh.order_header_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n        <field_name>event_description</field_name>\n\t\t<field_name>event_image</field_name>\n\t\t<field_name>order_id</field_name>\n\t\t<field_name>order_number</field_name>\n        <field_name>order_date</field_name>\n        <field_name>order_time</field_name>\n        <field_name>user</field_name>\n\t\t<field_name>cash_desk</field_name>\n\t\t<field_name>delivery</field_name>\n        <field_name>table_number</field_name>\n        <field_name>covers</field_name>\n\t\t<field_name>customer_name</field_name>\n\t\t<field_name>total_amount</field_name>\n        <field_name>discount</field_name>\n\t\t<field_name>amount_due</field_name>\n        <field_name>cash</field_name>\n\t\t<field_name>change</field_name>\n\t\t<field_name>department_sorting</field_name>\n\t\t<field_name>item_sorting</field_name>\n        <field_name>item</field_name>\n        <field_name>quantity</field_name>\n        <field_name>price</field_name>\n\t\t<field_name>amount</field_name>\n    </columns>\n    <parameters>\n    </parameters>\n    <header>\n    </header>\n    <groups>\n        <group field="order_id" reverse="false">\n            <group_header>\n                <band>\n\t\t\t\t\t<execute trigger="before">\n# this are required only for center text including labels\n# table label\nband[2][0].value = f'Table: {record['table_number'] or ""}'\n# name label\nif record['customer_name']:\n\tband[3].is_visible = True\n\tband[3][0].value = f'Name: {record['customer_name']}'\nelse:\n\tband[3].is_visible = False\n# covers label\nband[4][0].value = f'Covers: {record['covers']}'\n            \t\t</execute>\n                \t<row>\n                   \t\t<special width="48" font="a" align="center" double_height="true">event_description</special>\n                \t</row>\n                \t<row>\n                   \t\t<label width="8">Order:</label>\n                    \t<field width="6" align="left">order_number</field>\n                    \t<label width="6">Date:</label>\n                    \t<field width="12" align="left">order_date</field>\n                    \t<label width="6">Time:</label>\n                    \t<field width="10" align="left">order_time</field> <!-- total 48 chaars -->\n                \t</row>\n\t\t\t\t\t<row> <!-- table -->\n                   \t\t<label width="48" double_height="true" align="center">replaced_text</label> <!-- total 48 chaars -->\n                \t</row>\n\t\t\t\t\t<row> <!-- name -->\n                   \t\t<label width="48" double_height="true" align="center">replaced_text</label> <!-- total 48 chaars -->\n                \t</row>\n\t\t\t\t\t<row> <!-- covers -->\n\t\t\t\t\t\t<label width="48" double_height="true" align="center">replaced_text</label>\n                \t</row>\n\t\t\t\t\t<feed/>\n\t\t\t\t</band>\n            </group_header>\n            <group_footer>\n                <band>\n\t\t\t\t\t<feed count="2"/>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="64" align="center" font="b">pySagra - info@paolodestefani.it</label>\n\t\t\t\t\t</row>\n\t\t\t\t\t<cut/>\n                </band>\n            </group_footer>\n        </group>\n    </groups>\n    <details>\n    </details>\n</report>	f
2026-12-07 21:05:05.584+01	system	2026-12-07 21:05:05.584+01	system	0	56	E	escpos_order_report_cover_copy	it_IT	ORDER_COVER	Stampa ordine ESC/POS copia coperti	<report version="1.0" print_method="ESC/POS">\n    <options>\n\t\t<document_name type="str">Stampa ordine ESC/POS copia coperti</document_name>\n\t\t<lang type="str">IT</lang>\n        <printer_profile type="str">TM-T20II</printer_profile>\n        <charcode type="str">AUTO</charcode>\n        <font type="str">a</font> <!-- Font A -->\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tev.description,\n\tev.image,\n\toh.order_header_id,\n\toh.order_number,\n\toh.order_date,\n\toh.order_time,\n\toh.created_by,\n\toh.cash_desk,\n\toh.delivery,\n\toh.table_num,\n\toh.covers,\n\toh.customer_name,\n\toh.total_amount,\n\toh.discount,\n\toh.total_amount - oh.discount AS amount_due,\n\toh.cash,\n\toh.change,\n\tdp.sorting,\n\tit.sorting,\n\tit.customer_description || ' ' || coalesce(ol.variants, ''),\n\tol.quantity,\n\tol.price,\n\tol.amount\nFROM company.order_header oh\nJOIN company.order_line ol ON oh.order_header_id = ol.order_header_id\nJOIN company.event ev ON oh.event_id = ev.event_id\nJOIN company.item it ON ol.item_id = it.item_id\nJOIN company.department dp ON it.department_id = dp.department_id\n\t\t</select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="order_id" description="Order Id" type="int">oh.order_header_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n        <field_name>event_description</field_name>\n\t\t<field_name>event_image</field_name>\n\t\t<field_name>order_id</field_name>\n\t\t<field_name>order_number</field_name>\n        <field_name>order_date</field_name>\n        <field_name>order_time</field_name>\n        <field_name>user</field_name>\n\t\t<field_name>cash_desk</field_name>\n\t\t<field_name>delivery</field_name>\n        <field_name>table_number</field_name>\n        <field_name>covers</field_name>\n\t\t<field_name>customer_name</field_name>\n\t\t<field_name>total_amount</field_name>\n        <field_name>discount</field_name>\n\t\t<field_name>amount_due</field_name>\n        <field_name>cash</field_name>\n\t\t<field_name>change</field_name>\n\t\t<field_name>department_sorting</field_name>\n\t\t<field_name>item_sorting</field_name>\n        <field_name>item</field_name>\n        <field_name>quantity</field_name>\n        <field_name>price</field_name>\n\t\t<field_name>amount</field_name>\n    </columns>\n    <parameters>\n    </parameters>\n    <header>\n    </header>\n    <groups>\n        <group field="order_id" reverse="false">\n            <group_header>\n                <band>\n\t\t\t\t\t<execute trigger="before">\n# this are required only for center text including labels\n# table label\nband[2][0].value = f'Tavolo: {record['table_number'] or ""}'\n# name label\nif record['customer_name']:\n\tband[3].is_visible = True\n\tband[3][0].value = f'Nome: {record['customer_name']}'\nelse:\n\tband[3].is_visible = False\n# covers label\nband[4][0].value = f'Coperti: {record['covers']}'\n            \t\t</execute>\n                \t<row>\n                   \t\t<special width="48" font="a" align="center" double_height="true">event_description</special>\n                \t</row>\n                \t<row>\n                   \t\t<label width="8">Ordine:</label>\n                    \t<field width="6" align="left">order_number</field>\n                    \t<label width="6">Data:</label>\n                    \t<field width="12" align="left">order_date</field>\n                    \t<label width="5">Ora:</label>\n                    \t<field width="11" align="left">order_time</field> <!-- total 48 chaars -->\n                \t</row>\n\t\t\t\t\t<row> <!-- table -->\n                   \t\t<label width="48" double_height="true" align="center">replaced_text</label> <!-- total 48 chaars -->\n                \t</row>\n\t\t\t\t\t<row> <!-- name -->\n                   \t\t<label width="48" double_height="true" align="center">replaced_text</label> <!-- total 48 chaars -->\n                \t</row>\n\t\t\t\t\t<row> <!-- covers -->\n\t\t\t\t\t\t<label width="48" double_height="true" align="center">replaced_text</label>\n                \t</row>\n\t\t\t\t\t<feed/>\n\t\t\t\t</band>\n            </group_header>\n            <group_footer>\n                <band>\n\t\t\t\t\t<feed count="2"/>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="64" align="center" font="b">pySagra - info@paolodestefani.it</label>\n\t\t\t\t\t</row>\n\t\t\t\t\t<cut/>\n                </band>\n            </group_footer>\n        </group>\n    </groups>\n    <details>\n    </details>\n</report>	f
2026-12-07 21:05:05.586+01	system	2026-12-07 21:05:05.586+01	system	0	57	E	escpos_order_list_report	en_US	ORDER_LIST	Order list report ESC/POS	<report version="1.0" print_method="ESC/POS">\n    <options>\n\t\t<document_name type="str">Order list report ESC/POS</document_name>\n\t\t<lang type="str">EN</lang>\n        <printer_profile type="str">TM-T20II</printer_profile>\n        <charcode type="str">AUTO</charcode>\n        <font type="str">b</font> <!-- Font a = 48 columns Font b = 64 columns -->\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\toh.order_header_id,\n\toh.event_id,  \n    ev.description, \n\tev.start_date,\n\tev.end_date,\n    oh.order_number,\n    oh.order_date,\n    oh.order_time,\n    oh.stat_order_date,\n    oh.stat_order_day_part,\n    oh.cash_desk,\n    oh.delivery,\n    oh.table_num,\n    oh.customer_name,\n    oh.covers,\n    oh.total_amount - oh.discount,\n    oh.discount,\n    oh.cash,\n    oh.change,\n    oh.status,\n    oh.fulfillment_date,\n    ol.order_line_id,\n    ol.item_id,\n    it.description,\n    ol.variants,\n    ol.quantity,\n    ol.price,\n    ol.amount\nFROM order_header oh\nJOIN order_line ol ON oh.order_header_id = ol.order_header_id\nJOIN event ev ON oh.event_id = ev.event_id\nJOIN item it ON ol.item_id = it.item_id;\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="event" description="Event" type="int" reference="eventList">oh.event_id</condition>\n\t\t\t<condition code="event_description" description="Event description" type="str">ev.description</condition>\n\t\t\t<condition code="order_date" description="Order date" type="date">oh.order_date</condition>\n        </conditions>\n    </query>\n\t <parameters>\n        <parameter type="bool" id="print_details" default="False">Print report details</parameter>\n    </parameters>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n        <field_name>order_id</field_name>\n        <field_name>event_id</field_name>\n\t\t<field_name>event_description</field_name>\n\t\t<field_name>start_date</field_name>\n\t\t<field_name>end_date</field_name>\n\t\t<field_name>order_number</field_name>\n\t\t<field_name>order_date</field_name>\n        <field_name>order_time</field_name>\n        <field_name>stat_order_date</field_name>\n\t\t<field_name>stat_order_day_part</field_name>\n\t\t<field_name>cash_desk</field_name>\n\t\t<field_name>delivery</field_name>\n\t\t<field_name>table_num</field_name>\n\t\t<field_name>customer_name</field_name>\n\t\t<field_name>covers</field_name>\n\t\t<field_name>total_amount</field_name>\n\t\t<field_name>discount</field_name>\n\t\t<field_name>cash</field_name>\n\t\t<field_name>change</field_name>\n\t\t<field_name>status</field_name>\n\t\t<field_name>fulfillment_date</field_name>\n\t\t<field_name>detail_id</field_name>\n\t\t<field_name>item</field_name>\n\t\t<field_name>item_description</field_name>\n\t\t<field_name>variants</field_name>\n\t\t<field_name>quantity</field_name>\n\t\t<field_name>price</field_name>\n\t\t<field_name>amount</field_name>\n    </columns>\n    <parameters>\n    </parameters>\n    <header>\n\t\t <band>\n\t\t\t<row>\n\t\t\t\t<label width="9">Company:</label>\n\t\t\t\t<special width="40">company_description</special>\n\t\t\t\t<label width="6">Date:</label>\n\t\t\t\t<special width="9" align="right">print_date</special>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="64" align="center" double_height="true">ORDER LIST REPORT</label>\n\t\t\t</row>\n\t\t</band>\n\t\t<band>\n\t\t\t<row>\n\t\t\t\t<label width="8">Event:</label>\n\t\t\t\t<field width="56">event_description</field>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="6">From:</label>\n\t\t\t\t<field width="20">start_date</field>\n\t\t\t\t<label width="4">To:</label>\n\t\t\t\t<field width="20">end_date</field>\n\t\t\t</row>\n\t\t\t<feed/>\n\t\t</band>\n\t\t<band>\n\t\t\t<row>\n            \t<label width="7" bold="true">Number</label>\n\t\t\t\t<label width="10" bold="true">Date</label>\n\t\t\t\t<label width="8" bold="true">Time</label>\n\t\t\t\t<label width="9" bold="true">Cashdesk</label>\n\t\t\t\t<label width="2" bold="true">D</label>\n\t\t\t\t<label width="7" bold="true">Table</label>\n\t\t\t\t<label width="9" bold="true" can_grow="False">Customer</label>\n\t\t\t\t<label width="5" bold="true">Cov.</label>\n\t\t\t\t<label width="7" bold="true" align="right">Total</label>\n\t\t\t</row>\n\t\t</band>\n\t\t<band is_visible_parameter="print_details">\n\t\t\t<row>\n            \t<label width="2" bold="true"></label><!-- spacer -->\n\t\t\t\t<label width="23" bold="true">Item</label>\n\t\t\t\t<label width="9" bold="true" align="right">Quantity</label>\n\t\t\t\t<label width="9" bold="true" align="right">Price</label>\n\t\t\t\t<label width="9" bold="true" align="right">Amount</label>\n\t\t\t</row>\n\t\t</band>\n\t\t<band>\n\t\t\t<line width="max"/>\n\t\t</band>\n    </header>\n    <groups>\n        <!-- groups are nested -->\n        <group field="event_id" reverse="False"><!-- event group -->\n            <group_header>\n            </group_header>\n\t\t\t<group_footer>\n\t\t\t\t<band>\n\t\t\t\t\t<line width="max"/>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="50" bold="true" align="right">Total:</label>\n\t\t\t\t\t\t<summary function="sum" on_related_field="order_id" width="14" align="right" format="currency" bold="true">total_amount</summary>\n\t\t\t\t\t</row>\n\t\t\t\t</band>\n\t\t\t</group_footer>\n        </group>\n\t\t<group field="order_id">\n            <group_header>\n\t\t\t\t<band>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<field width="7">order_number</field>\n\t\t\t\t\t\t<field width="10">order_date</field>\n\t\t\t\t\t\t<field width="8" format="hh:mm">order_time</field>\n\t\t\t\t\t\t<field width="9">cash_desk</field>\n\t\t\t\t\t\t<field width="2">delivery</field>\n\t\t\t\t\t\t<field width="7">table_num</field>\n\t\t\t\t\t\t<field width="9" can_grow="false">customer_name</field>\n\t\t\t\t\t\t<field width="5">covers</field>\n\t\t\t\t\t\t<field width="7" bold="true" align="right">total_amount</field>\n\t\t\t\t\t</row>\n       \t\t\t</band>\n            </group_header>\n\t\t\t<group_footer>\n\t\t\t</group_footer>\n        </group>\n    </groups>\n    <details>\n\t\t<band is_visible_parameter="print_details">\n\t\t\t<execute trigger="before">\nif record['variants']:\n\tband[0][1].value = record['item_description'] + ' ' + record['variants']\nelse:\n\tband[0][1].value = record['item_description']\n\t\t\t</execute>\n\t\t\t\t<row>\n\t\t\t\t\t<label width="2"></label><!-- spacer -->\n\t\t\t\t\t<label width="23">replaced text</label>\n\t\t\t\t\t<field width="9" align="right" format="quantity">quantity</field>\n\t\t\t\t\t<field width="9" align="right" format="price">price</field>\n\t\t\t\t\t<field width="9" align="right" format="amount">amount</field>\n\t\t\t\t</row>\n\t\t</band>\n    </details>\n\t<footer>\n\t\t<band>\n\t\t\t<feed count="2"/>\n\t\t\t<row>\n\t\t\t\t<label width="64" align="center" font="b">pySagra - info@paolodestefani.it</label>\n\t\t\t</row>\n\t\t\t<cut/>\n\t\t</band>\n\t</footer>\n</report>	f
2026-12-07 21:05:05.589+01	system	2026-12-07 21:05:05.589+01	system	0	58	E	escpos_order_list_report	it_IT	ORDER_LIST	Stampa elenco ordini ESC/POS	<report version="1.0" print_method="ESC/POS">\n    <options>\n\t\t<document_name type="str">Stampa lista ordini ESC/POS</document_name>\n\t\t<lang type="str">IT</lang>\n        <printer_profile type="str">TM-T20II</printer_profile>\n        <charcode type="str">AUTO</charcode>\n        <font type="str">b</font> <!-- Font a = 48 columns Font b = 64 columns -->\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\toh.order_header_id,\n\toh.event_id,  \n    ev.description, \n\tev.start_date,\n\tev.end_date,\n    oh.order_number,\n    oh.order_date,\n    oh.order_time,\n    oh.stat_order_date,\n    oh.stat_order_day_part,\n    oh.cash_desk,\n    oh.delivery,\n    oh.table_num,\n    oh.customer_name,\n    oh.covers,\n    oh.total_amount - oh.discount,\n    oh.discount,\n    oh.cash,\n    oh.change,\n    oh.status,\n    oh.fulfillment_date,\n    ol.order_line_id,\n    ol.item_id,\n    it.description,\n    ol.variants,\n    ol.quantity,\n    ol.price,\n    ol.amount\nFROM order_header oh\nJOIN order_line ol ON oh.order_header_id = ol.order_header_id\nJOIN event ev ON oh.event_id = ev.event_id\nJOIN item it ON ol.item_id = it.item_id;\n        </select>\n\t\t<where>oh.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="event" description="Evento" type="int" reference="eventList">oh.event_id</condition>\n\t\t\t<condition code="event_description" description="Descrizione evento" type="str">ev.description</condition>\n\t\t\t<condition code="order_date" description="Data ordine" type="date">oh.order_date</condition>\n        </conditions>\n    </query>\n\t <parameters>\n        <parameter type="bool" id="print_details" default="False">Stampa dettaglio</parameter>\n    </parameters>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n        <field_name>order_id</field_name>\n        <field_name>event_id</field_name>\n\t\t<field_name>event_description</field_name>\n\t\t<field_name>start_date</field_name>\n\t\t<field_name>end_date</field_name>\n\t\t<field_name>order_number</field_name>\n\t\t<field_name>order_date</field_name>\n        <field_name>order_time</field_name>\n        <field_name>stat_order_date</field_name>\n\t\t<field_name>stat_order_day_part</field_name>\n\t\t<field_name>cash_desk</field_name>\n\t\t<field_name>delivery</field_name>\n\t\t<field_name>table_num</field_name>\n\t\t<field_name>customer_name</field_name>\n\t\t<field_name>covers</field_name>\n\t\t<field_name>total_amount</field_name>\n\t\t<field_name>discount</field_name>\n\t\t<field_name>cash</field_name>\n\t\t<field_name>change</field_name>\n\t\t<field_name>status</field_name>\n\t\t<field_name>fulfillment_date</field_name>\n\t\t<field_name>detail_id</field_name>\n\t\t<field_name>item</field_name>\n\t\t<field_name>item_description</field_name>\n\t\t<field_name>variants</field_name>\n\t\t<field_name>quantity</field_name>\n\t\t<field_name>price</field_name>\n\t\t<field_name>amount</field_name>\n    </columns>\n    <parameters>\n    </parameters>\n    <header>\n\t\t <band>\n\t\t\t<row>\n\t\t\t\t<label width="9">Azienda:</label>\n\t\t\t\t<special width="40">company_description</special>\n\t\t\t\t<label width="6">Data:</label>\n\t\t\t\t<special width="9" align="right">print_date</special>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="64" align="center" double_height="true">STAMPA ELENCO ORDINI</label>\n\t\t\t</row>\n\t\t</band>\n\t\t<band>\n\t\t\t<row>\n\t\t\t\t<label width="8">Evento:</label>\n\t\t\t\t<field width="56">event_description</field>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="6">Dal:</label>\n\t\t\t\t<field width="20">start_date</field>\n\t\t\t\t<label width="4">Al:</label>\n\t\t\t\t<field width="20">end_date</field>\n\t\t\t</row>\n\t\t\t<feed/>\n\t\t</band>\n\t\t<band>\n\t\t\t<row>\n            \t<label width="7" bold="true">Numero</label>\n\t\t\t\t<label width="10" bold="true">Data</label>\n\t\t\t\t<label width="8" bold="true">Ora</label>\n\t\t\t\t<label width="9" bold="true">Cassa</label>\n\t\t\t\t<label width="2" bold="true">C</label>\n\t\t\t\t<label width="7" bold="true">Tavolo</label>\n\t\t\t\t<label width="9" bold="true" can_grow="false">Cliente</label>\n\t\t\t\t<label width="5" bold="true">Cop.</label>\n\t\t\t\t<label width="7" bold="true" align="right">Totale</label>\n\t\t\t</row>\n\t\t</band>\n\t\t<band is_visible_parameter="print_details">\n\t\t\t<row>\n            \t<label width="2" bold="true"></label><!-- spacer -->\n\t\t\t\t<label width="23" bold="true">Articolo</label>\n\t\t\t\t<label width="9" bold="true" align="right">Quantità</label>\n\t\t\t\t<label width="9" bold="true" align="right">Prezzo</label>\n\t\t\t\t<label width="9" bold="true" align="right">Importo</label>\n\t\t\t</row>\n\t\t</band>\n\t\t<band>\n\t\t\t<line width="max"/>\n\t\t</band>\n    </header>\n    <groups>\n        <!-- groups are nested -->\n        <group field="event_id" reverse="False"><!-- event group -->\n            <group_header>\n            </group_header>\n\t\t\t<group_footer>\n\t\t\t\t<band>\n\t\t\t\t\t<line width="max"/>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="50" bold="true" align="right">Totale:</label>\n\t\t\t\t\t\t<summary function="sum" on_related_field="order_id" width="14" align="right" format="currency" bold="true">total_amount</summary>\n\t\t\t\t\t</row>\n\t\t\t\t</band>\n\t\t\t</group_footer>\n        </group>\n\t\t<group field="order_id">\n            <group_header>\n\t\t\t\t<band>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<field width="7">order_number</field>\n\t\t\t\t\t\t<field width="10">order_date</field>\n\t\t\t\t\t\t<field width="8" format="hh:mm">order_time</field>\n\t\t\t\t\t\t<field width="9">cash_desk</field>\n\t\t\t\t\t\t<field width="2">delivery</field>\n\t\t\t\t\t\t<field width="7">table_num</field>\n\t\t\t\t\t\t<field width="9" can_grow="False">customer_name</field>\n\t\t\t\t\t\t<field width="5">covers</field>\n\t\t\t\t\t\t<field width="7" bold="true" align="right">total_amount</field>\n\t\t\t\t\t</row>\n       \t\t\t</band>\n            </group_header>\n\t\t\t<group_footer>\n\t\t\t</group_footer>\n        </group>\n    </groups>\n    <details>\n\t\t<band is_visible_parameter="print_details">\n\t\t\t<execute trigger="before">\nif record['variants']:\n\tband[0][1].value = record['item_description'] + ' ' + record['variants']\nelse:\n\tband[0][1].value = record['item_description']\n\t\t\t</execute>\n\t\t\t\t<row>\n\t\t\t\t\t<label width="2"></label><!-- spacer -->\n\t\t\t\t\t<label width="23">replaced text</label>\n\t\t\t\t\t<field width="9" align="right" format="quantity">quantity</field>\n\t\t\t\t\t<field width="9" align="right" format="price">price</field>\n\t\t\t\t\t<field width="9" align="right" format="amount">amount</field>\n\t\t\t\t</row>\n\t\t</band>\n    </details>\n\t<footer>\n\t\t<band>\n\t\t\t<feed count="2"/>\n\t\t\t<row>\n\t\t\t\t<label width="64" align="center" font="b">pySagra - info@paolodestefani.it</label>\n\t\t\t</row>\n\t\t\t<cut/>\n\t\t</band>\n\t</footer>\n</report>	f
2026-12-07 21:05:05.591+01	system	2026-12-07 21:05:05.591+01	system	0	59	E	escpos_inventory	en_US	INVENTORY	Inventory ESC/POS	<report version="1.0" print_method="ESC/POS">\n    <options>\n\t\t<document_name type="str">Inventory ESC/POS</document_name>\n\t\t<lang type="str">EN</lang>\n        <printer_profile type="str">TM-T20II</printer_profile>\n        <charcode type="str">AUTO</charcode>\n        <font type="str">b</font> <!-- Font a = 48 columns Font b = 64 columns -->\n    </options>\n   <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tiv.event_id \t\t\t\tAS event, \n\tev.description \t\t\t\tAS event_description,\n\tev.start_date\t\t\t\tAS start_date,\n\tev.end_date\t\t\t\t\tAS end_date,\n    dp.department_id\t\t\tAS department,\n    dp.description \t\t\t\tAS department_description,\n    iv.item_id \t\t\t\t\tAS item,\n    it.description \t\t\t\tAS item_description,\n\tit.has_inventory_control \tAS inventory_control,\n\tit.has_delivered_control \tAS delivered_control,\n\tiv.loaded\t\t\t\t\tAS loaded,\n    iv.unloaded \t\t\t\tAS unloaded,\n\tiv.stock\t\t\t\t\tAS stock,\n\tiv.ordered\t\t\t\t\tAS ordered,\n\tiv.available\t\t\t\tAS available\nFROM inventory iv\nJOIN event ev ON iv.event_id = ev.event_id\nJOIN item it ON iv.item_id = it.item_id\nJOIN department dp ON it.department_id = dp.department_id\n        </select>\n\t\t<where>iv.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n\t\t\t<condition code="event" description="Event" type="int" reference="eventList">iv.event_id</condition>\n         \t<condition code="event_description" description="Event description" type="str">ev.description</condition>\n\t\t\t<condition code="department" description="Department" type="int">dp.department_id</condition>\n\t\t\t<condition code="department_description" description="Department description" type="str">dp.description</condition>\n\t\t\t<condition code="item" description="Item" type="int">iv.item_id</condition>\n\t\t\t<condition code="item_description" description="Item description" type="str">it.description</condition>\n\t\t\t<condition code="inventory_control" description="Inventory control" type="bool">it.has_inventory_control</condition>\n\t\t\t<condition code="delivered_control" description="Delivered control" type="bool">it.has_delivered_control</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n        <field_name>event</field_name>\n\t\t<field_name>event_description</field_name>\n\t\t<field_name>start_date</field_name>\n\t\t<field_name>end_date</field_name>\n        <field_name>department</field_name>\n\t\t<field_name>department_description</field_name>\n\t\t<field_name>item</field_name>\n\t\t<field_name>item_description</field_name>\n\t\t<field_name>inventory_control</field_name>\n\t\t<field_name>delivered_control</field_name>\n\t\t<field_name>loaded</field_name>\n\t\t<field_name>unloaded</field_name>\n\t\t<field_name>stock</field_name>\n\t\t<field_name>ordered</field_name>\n\t\t<field_name>available</field_name>\n    </columns>\n    <parameters>\n    </parameters>\n    <header>\n\t\t <band>\n\t\t\t<row>\n\t\t\t\t<label width="9">Company:</label>\n\t\t\t\t<special width="40">company_description</special>\n\t\t\t\t<label width="6">Date:</label>\n\t\t\t\t<special width="9" align="right">print_date</special>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="64" align="center" double_height="true">INVENTORY</label>\n\t\t\t</row>\n\t\t</band>\n    </header>\n\t<groups>\n\t\t<!-- groups are nested -->\n        <group field="event_description" reverse="False">\n\t\t\t<group_header>\n\t\t\t\t<band>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="8">Event:</label>\n\t\t\t\t\t\t<field width="40">event_description</field>\n\t\t\t\t\t</row>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="11" bold="true">Department</label>\n\t\t\t\t\t\t<label width="18" bold="true">Item</label>\n\t\t\t\t\t\t<label width="7" bold="true" align="right">Load</label>\n\t\t\t\t\t\t<label width="7" bold="true" align="right">Unloa</label>\n\t\t\t\t\t\t<label width="7" bold="true" align="right">Stock</label>\n\t\t\t\t\t\t<label width="7" bold="true" align="right">Order</label>\n\t\t\t\t\t\t<label width="7" bold="true" align="right">Avail</label>\n\t\t\t\t\t</row>\n\t\t\t\t\t<line width="max"/>\n\t\t\t\t</band>\n            </group_header>\n\t\t\t<group_footer>\n\t\t\t\t<band>\n\t\t\t\t\t<line width="max"/>\n\t\t\t\t</band>\n\t\t\t</group_footer>\n\t\t</group>\n\t\t<group field="department_description" reverse="False">\n\t\t</group>\n    </groups>\n    <details>\n\t\t<band>\n\t\t\t<row>\n\t\t\t\t<field width="11" suppress_repeated="true">department_description</field>\n\t\t\t\t<field width="18">item_description</field>\n\t\t\t\t<field width="7" format="quantity" align="right">loaded</field>\n\t\t\t\t<field width="7" format="quantity" align="right">unloaded</field>\n\t\t\t\t<field width="7" format="quantity" align="right">stock</field>\n\t\t\t\t<field width="7" format="quantity" align="right">ordered</field>\n\t\t\t\t<field width="7" format="quantity" align="right" bold="true" >available</field>\n\t\t\t</row>\n\t\t</band>\n    </details>\n\t<footer>\n\t\t<band>\n\t\t\t<feed count="2"/>\n\t\t\t<row>\n\t\t\t\t<label width="64" align="center" font="b">pySagra - info@paolodestefani.it</label>\n\t\t\t</row>\n\t\t\t<cut/>\n\t\t</band>\n\t</footer>\n</report>	f
2026-12-07 21:05:05.594+01	system	2026-12-07 21:05:05.594+01	system	0	60	E	escpos_inventory	it_IT	INVENTORY	Inventario ESC/POS	<report version="1.0" print_method="ESC/POS">\n    <options>\n\t\t<document_name type="str">Inventatio ESC/POS</document_name>\n\t\t<lang type="str">IT</lang>\n        <printer_profile type="str">TM-T20II</printer_profile>\n        <charcode type="str">AUTO</charcode>\n        <font type="str">b</font> <!-- Font a = 48 columns Font b = 64 columns -->\n    </options>\n   <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tiv.event_id \t\t\t\tAS event, \n\tev.description \t\t\t\tAS event_description,\n\tev.start_date\t\t\t\tAS start_date,\n\tev.end_date\t\t\t\t\tAS end_date,\n    dp.department_id\t\t\tAS department,\n    dp.description \t\t\t\tAS department_description,\n    iv.item_id \t\t\t\t\tAS item,\n    it.description \t\t\t\tAS item_description,\n\tit.has_inventory_control \tAS inventory_control,\n\tit.has_delivered_control \tAS delivered_control,\n\tiv.loaded\t\t\t\t\tAS loaded,\n    iv.unloaded \t\t\t\tAS unloaded,\n\tiv.stock\t\t\t\t\tAS stock,\n\tiv.ordered\t\t\t\t\tAS ordered,\n\tiv.available\t\t\t\tAS available\nFROM inventory iv\nJOIN event ev ON iv.event_id = ev.event_id\nJOIN item it ON iv.item_id = it.item_id\nJOIN department dp ON it.department_id = dp.department_id\n        </select>\n\t\t<where>iv.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n\t\t\t<condition code="event" description="Evento" type="int" reference="eventList">iv.event_id</condition>\n         \t<condition code="event_description" description="Descrizione evento" type="str">ev.description</condition>\n\t\t\t<condition code="department" description="Reparto" type="int">dp.department_id</condition>\n\t\t\t<condition code="department_description" description="Descrizione reparto" type="str">dp.description</condition>\n\t\t\t<condition code="item" description="Articolo" type="int">iv.item_id</condition>\n\t\t\t<condition code="item_description" description="Descrizione articolo" type="str">it.description</condition>\n\t\t\t<condition code="inventory_control" description="Controllo esistenza" type="bool">it.has_inventory_control</condition>\n\t\t\t<condition code="delivered_control" description="Controllo consegnato" type="bool">it.has_delivered_control</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a columnNumber/fieldName for every column of the dataset -->\n        <field_name>event</field_name>\n\t\t<field_name>event_description</field_name>\n\t\t<field_name>start_date</field_name>\n\t\t<field_name>end_date</field_name>\n        <field_name>department</field_name>\n\t\t<field_name>department_description</field_name>\n\t\t<field_name>item</field_name>\n\t\t<field_name>item_description</field_name>\n\t\t<field_name>inventory_control</field_name>\n\t\t<field_name>delivered_control</field_name>\n\t\t<field_name>loaded</field_name>\n\t\t<field_name>unloaded</field_name>\n\t\t<field_name>stock</field_name>\n\t\t<field_name>ordered</field_name>\n\t\t<field_name>available</field_name>\n    </columns>\n    <parameters>\n    </parameters>\n    <header>\n\t\t <band>\n\t\t\t<row>\n\t\t\t\t<label width="9">Azienda:</label>\n\t\t\t\t<special width="40">company_description</special>\n\t\t\t\t<label width="6">Data:</label>\n\t\t\t\t<special width="9" align="right">print_date</special>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="64" align="center" double_height="true">INVENTARIO</label>\n\t\t\t</row>\n\t\t</band>\n    </header>\n\t<groups>\n\t\t<!-- groups are nested -->\n        <group field="event_description" reverse="False">\n\t\t\t<group_header>\n\t\t\t\t<band>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="8">Evento:</label>\n\t\t\t\t\t\t<field width="40">event_description</field>\n\t\t\t\t\t</row>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="11" bold="true">Reparto</label>\n\t\t\t\t\t\t<label width="18" bold="true">Articolo</label>\n\t\t\t\t\t\t<label width="7" bold="true" align="right">Caric</label>\n\t\t\t\t\t\t<label width="7" bold="true" align="right">Scari</label>\n\t\t\t\t\t\t<label width="7" bold="true" align="right">Esist</label>\n\t\t\t\t\t\t<label width="7" bold="true" align="right">Ordin</label>\n\t\t\t\t\t\t<label width="7" bold="true" align="right">Dispo</label>\n\t\t\t\t\t</row>\n\t\t\t\t\t<line width="max"/>\n\t\t\t\t</band>\n            </group_header>\n\t\t\t<group_footer>\n\t\t\t\t<band>\n\t\t\t\t\t<line width="max"/>\n\t\t\t\t</band>\n\t\t\t</group_footer>\n\t\t</group>\n\t\t<group field="department_description" reverse="False">\n\t\t</group>\n    </groups>\n    <details>\n\t\t<band>\n\t\t\t<row>\n\t\t\t\t<field width="11" suppress_repeated="true">department_description</field>\n\t\t\t\t<field width="18">item_description</field>\n\t\t\t\t<field width="7" format="quantity" align="right">loaded</field>\n\t\t\t\t<field width="7" format="quantity" align="right">unloaded</field>\n\t\t\t\t<field width="7" format="quantity" align="right">stock</field>\n\t\t\t\t<field width="7" format="quantity" align="right">ordered</field>\n\t\t\t\t<field width="7" format="quantity" align="right" bold="true">available</field>\n\t\t\t</row>\n\t\t</band>\n    </details>\n\t<footer>\n\t\t<band>\n\t\t\t<feed count="2"/>\n\t\t\t<row>\n\t\t\t\t<label width="64" align="center" font="b">pySagra - info@paolodestefani.it</label>\n\t\t\t</row>\n\t\t\t<cut/>\n\t\t</band>\n\t</footer>\n</report>	f
2026-12-07 21:05:05.597+01	system	2026-12-07 21:05:05.597+01	system	0	62	E	escpos_ordered_delivered	it_IT	ORDERED_DELIVERED	Stampa ordinato consegnato ESC/POS	<report version="1.0" print_method="ESC/POS">\n    <options>\n\t\t<document_name type="str">Stampa ordinato consegnato ESC/POS</document_name>\n\t\t<lang type="str">IT</lang>\n        <printer_profile type="str">TM-T20II</printer_profile>\n        <charcode type="str">AUTO</charcode>\n        <font type="str">a</font> <!-- Font a = 48 columns Font b = 64 columns -->\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tod.event_id,\n\tev.description,\n    od.event_date,\n    od.day_part AS day_part,\n\tod.event_id::varchar || od.event_date::varchar || od.day_part AS break_on,\n    od.item_id,\n    it.description,\n\tod.ordered,\n    od.delivered\nFROM ordered_delivered od\nJOIN event ev ON od.event_id = ev.event_id\nJOIN item it ON od.item_id = it.item_id AND it.has_delivered_control IS true\n        </select>\n\t\t<where>od.company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="event" description="Evento" type="int">od.event_id</condition>\n\t\t\t<condition code="event_date" description="Giorno" type="date">od.event_date</condition>\n\t\t\t<condition code="day_part" description="Parte del giorno" type="str">od.day_part</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n\t\t<field_name>event</field_name>\n\t\t<field_name>event_description</field_name>\n\t\t<field_name>event_date</field_name>\n\t\t<field_name>day_part</field_name>\n\t\t<field_name>break_on</field_name>\n        <field_name>item</field_name>\n        <field_name>item_description</field_name>\n        <field_name>ordered</field_name>\n\t\t<field_name>delivered</field_name>\n    </columns>\n    <parameters>\n    </parameters>\n    <header>\n\t\t <band>\n\t\t\t<row>\n\t\t\t\t<label width="9">Azienda:</label>\n\t\t\t\t<special width="24">company_description</special>\n\t\t\t\t<label width="6">Data:</label>\n\t\t\t\t<special width="9" align="right">print_date</special>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="48" align="center" double_height="true">STAMPA ORDINATO CONSEGNATO</label>\n\t\t\t</row>\n\t\t</band>\n    </header>\n    <groups>\n\t\t<group field="break_on" reverse="false">\n            <group_header>\n\t\t\t\t<band>\n\t\t\t\t\t<execute trigger="before">\n# set day part\nband[1][3].value = 'Pranzo' if record['day_part'] == 'L' else 'Cena'\n            \t\t</execute>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="8">Evento:</label>\n\t\t\t\t\t\t<field width="40">event_description</field>\n\t\t\t\t\t</row>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="8">Data:</label>\n\t\t\t\t\t\t<field width="12">event_date</field>\n\t\t\t\t\t\t<label width="5">P/C:</label>\n\t\t\t\t\t\t<label width="23">replaced_text</label>\n\t\t\t\t\t</row>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="24" bold="true">Articolo</label>\n\t\t\t\t\t\t<label width="12" bold="true" align="right">Ordinato</label>\n\t\t\t\t\t\t<label width="12" bold="true" align="right">Consegnato</label>\n\t\t\t\t\t</row>\n\t\t\t\t\t<line width="max"/>\n\t\t\t\t</band>\n            </group_header>\n\t\t\t<group_footer>\n\t\t\t\t<band>\n\t\t\t\t\t<line width="max"/>\n\t\t\t\t</band>\n\t\t\t</group_footer>\n\t\t</group>\n    </groups>\n    <details>\n\t\t<band><!-- whole day -->\n\t\t\t<row>\n\t\t\t\t<field width="24">item_description</field>\n\t\t\t\t<field width="12" align="right" format="quantity">ordered</field>\n\t\t\t\t<field width="12" align="right" format="quantity">delivered</field>\n\t\t\t</row>\n\t\t</band>\n    </details>\n\t<footer>\n\t\t<band>\n\t\t\t<feed count="2"/>\n\t\t\t<row>\n\t\t\t\t<label width="64" align="center" font="b">pySagra - info@paolodestefani.it</label>\n\t\t\t</row>\n\t\t\t<cut/>\n\t\t</band>\n\t</footer>\n</report>	f
2026-12-07 21:05:05.599+01	system	2026-12-07 21:05:05.599+01	system	0	63	E	escpos_sales_summary	en_US	SALES_SUMMARY	Sales summary ESC/POS	<report version="1.0" print_method="ESC/POS">\n    <options>\n\t\t<document_name type="str">Sales summary report ESC/POS</document_name>\n\t\t<lang type="str">EN</lang>\n        <printer_profile type="str">TM-T20II</printer_profile>\n        <charcode type="str">AUTO</charcode>\n        <font type="str">b</font> <!-- Font a = 48 columns Font b = 64 columns -->\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tevent_id,\n    event_description,\n\tstart_date,\n\tend_date,\n    order_date,\n\tnum_orders_lunch,\n\tnum_orders_dinner,\n    num_orders_lunch + num_orders_dinner AS num_orders,\n\tnum_covers_lunch,\n\tnum_covers_dinner,\n    num_covers_lunch + num_covers_dinner AS num_covers,\n\ttake_away_lunch,\n\ttake_away_dinner,\n    take_away_lunch + take_away_dinner AS take_away,\n\ttable_lunch,\n\ttable_dinner,\n    table_lunch + table_dinner AS table,\n\tamount_lunch,\n\tamount_dinner,\n    amount_lunch + amount_dinner AS amount,\n\tdiscount_lunch,\n\tdiscount_dinner,\n    discount_lunch + discount_dinner AS discount,\n\telectronic_lunch,\n\telectronic_dinner,\n\telectronic_lunch + electronic_dinner AS electronic,\n\tcash_lunch,\n\tcash_dinner,\n\tcash_lunch + cash_dinner AS cash,\n\ttotal_lunch AS total_lunch,\n\ttotal_dinner AS total_dinner,\n    total_lunch + total_dinner AS total\nFROM vw_sales_summary\n        </select>\n\t\t<where>company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="event" description="Event" type="int">event_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n        <field_name>event</field_name>\n        <field_name>event_description</field_name>\n\t\t<field_name>start_date</field_name>\n\t\t<field_name>end_date</field_name>\n\t\t<field_name>order_date</field_name>\n\t\t<field_name>num_orders_lunch</field_name>\n\t\t<field_name>num_orders_dinner</field_name>\n\t\t<field_name>num_orders</field_name>\n\t\t<field_name>num_covers_lunch</field_name>\n\t\t<field_name>num_covers_dinner</field_name>\n\t\t<field_name>num_covers</field_name>\n\t\t<field_name>take_away_lunch</field_name>\n\t\t<field_name>take_away_dinner</field_name>\n\t\t<field_name>take_away</field_name>\n\t\t<field_name>table_lunch</field_name>\n\t\t<field_name>table_dinner</field_name>\n\t\t<field_name>table</field_name>\n\t\t<field_name>amount_lunch</field_name>\n\t\t<field_name>amount_dinner</field_name>\n\t\t<field_name>amount</field_name>\n\t\t<field_name>discount_lunch</field_name>\n\t\t<field_name>discount_dinner</field_name>\n\t\t<field_name>discount</field_name>\n\t\t<field_name>electronic_lunch</field_name>\n\t\t<field_name>electronic_dinner</field_name>\n\t\t<field_name>electronic</field_name>\n\t\t<field_name>cash_lunch</field_name>\n\t\t<field_name>cash_dinner</field_name>\n\t\t<field_name>cash</field_name>\n\t\t<field_name>total_lunch</field_name>\n\t\t<field_name>total_dinner</field_name>\n\t\t<field_name>total</field_name>\n    </columns>\n    <parameters>\n\t\t<parameter type="bool" id="print_details" default="False">Print daily details</parameter>\n    </parameters>\n    <header>\n\t\t <band>\n\t\t\t<row>\n\t\t\t\t<label width="9">Company:</label>\n\t\t\t\t<special width="40">company_description</special>\n\t\t\t\t<label width="6">Date:</label>\n\t\t\t\t<special width="9" align="right">print_date</special>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="64" align="center" double_height="true">SALES SUMMARY REPORT</label>\n\t\t\t</row>\n\t\t</band>\n\t\t<band>\n\t\t\t<row>\n\t\t\t\t<label width="8">Event:</label>\n\t\t\t\t<field width="56">event_description</field>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="6">From:</label>\n\t\t\t\t<field width="20">start_date</field>\n\t\t\t\t<label width="4">To:</label>\n\t\t\t\t<field width="20">end_date</field>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="10" bold="true">Date</label>\n\t\t\t\t<label width="8" bold="true" align="right">Orders</label>\n\t\t\t\t<label width="12" bold="true" align="right">TakeAway</label>\n\t\t\t\t<label width="12" bold="true" align="right">Amount</label>\n\t\t\t\t<label width="12" bold="true" align="right">Electronic</label>\n\t\t\t\t<label width="10" bold="true" align="right">Total</label>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="10"></label><!-- Spacer -->\n\t\t\t\t<label width="8" bold="true" align="right">Covers</label>\n\t\t\t\t<label width="12" bold="true" align="right">Table</label>\n\t\t\t\t<label width="12" bold="true" align="right">Discount</label>\n\t\t\t\t<label width="12" bold="true" align="right">Cash</label>\n\t\t\t</row>\n\t\t\t<line width="max"/>\n\t\t</band>\n    </header>\n    <groups>\n\t\t<group field="event" reverse="false"><!-- event group -->\n            <group_header>\n            </group_header>\n\t\t\t<group_footer>\n\t\t\t\t<band>\n\t\t\t\t\t<line width="max"/>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="54" bold="true" align="right">Event total:</label>\n\t\t\t\t\t\t<summary width="10" function="sum" align="right" bold="true" format="currency">total</summary>\n\t\t\t\t\t</row>\n\t\t\t\t</band>\n\t\t\t</group_footer>\n\t\t</group>\n\t\t<group field="order_date" reverse="false">\n\t\t\t<group_header>\n          \t</group_header>\n            <group_footer>\n            </group_footer>\n\t\t</group>\n    </groups>\n    <details>\n\t\t<band><!-- whole day -->\n\t\t\t<row>\n\t\t\t\t<field width="10">order_date</field>\n\t\t\t\t<field width="8" align="right">num_orders</field>\n\t\t\t\t<field width="12" align="right">take_away</field>\n\t\t\t\t<field width="12" align="right">amount</field>\n\t\t\t\t<field width="12" align="right">electronic</field>\n\t\t\t\t<field width="10" align="right" bold="true">total</field>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="10"></label>\n\t\t\t\t<field width="8" align="right">num_covers</field>\n\t\t\t\t<field width="12" align="right">table</field>\n\t\t\t\t<field width="12" align="right">discount</field>\n\t\t\t\t<field width="12" align="right">cash</field>\n\t\t\t</row>\n\t\t</band>\n\t\t<band is_visible_parameter="print_details">\n\t\t\t<!-- lunch -->\n\t\t\t<row>\n\t\t\t\t<label width="10" align="right">Lunch</label>\n\t\t\t\t<field width="8" align="right">num_orders_lunch</field>\n\t\t\t\t<field width="12" align="right">take_away_lunch</field>\n\t\t\t\t<field width="12" align="right">amount_lunch</field>\n\t\t\t\t<field width="12" align="right">electronic_lunch</field>\n\t\t\t\t<field width="10" align="right" bold="true">total_lunch</field>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="10"></label>\n\t\t\t\t<field width="8" align="right">num_covers_lunch</field>\n\t\t\t\t<field width="12" align="right">table_lunch</field>\n\t\t\t\t<field width="12" align="right">discount_lunch</field>\n\t\t\t\t<field width="12" align="right">cash_lunch</field>\n\t\t\t</row>\n\t\t\t<!-- dinner -->\n\t\t\t<row>\n\t\t\t\t<label width="10" align="right">Dinner</label>\n\t\t\t\t<field width="8" align="right">num_orders_dinner</field>\n\t\t\t\t<field width="12" align="right">take_away_dinner</field>\n\t\t\t\t<field width="12" align="right">amount_dinner</field>\n\t\t\t\t<field width="12" align="right">electronic_dinner</field>\n\t\t\t\t<field width="10" align="right" bold="true">total_dinner</field>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="10"></label>\n\t\t\t\t<field width="8" align="right">num_covers_dinner</field>\n\t\t\t\t<field width="12" align="right">table_dinner</field>\n\t\t\t\t<field width="12" align="right">discount_dinner</field>\n\t\t\t\t<field width="12" align="right">cash_dinner</field>\n\t\t\t</row>\n\t\t</band>\n    </details>\n\t<footer>\n\t\t<band>\n\t\t\t<feed count="2"/>\n\t\t\t\t<row>\n\t\t\t\t\t<label width="64" align="center" font="b">pySagra - info@paolodestefani.it</label>\n\t\t\t\t</row>\n\t\t\t<cut/>\n\t\t</band>\n\t</footer>\n</report>	f
2026-12-07 21:05:05.602+01	system	2026-12-07 21:05:05.602+01	system	0	64	E	escpos_sales_summary	it_IT	SALES_SUMMARY	Stampa riepilogo vendite ESC/POS	<report version="1.0" print_method="ESC/POS">\n    <options>\n\t\t<document_name type="str">Stampa riepilogo vendite ESC/POS</document_name>\n\t\t<lang type="str">IT</lang>\n        <printer_profile type="str">TM-T20II</printer_profile>\n        <charcode type="str">AUTO</charcode>\n        <font type="str">b</font><!-- Font a = 48 columns Font b = 64 columns -->\n    </options>\n    <query>\n        <select><!-- Select query without where and order by clause -->\nSELECT \n\tevent_id,\n    event_description,\n\tstart_date,\n\tend_date,\n    order_date,\n\tnum_orders_lunch,\n\tnum_orders_dinner,\n    num_orders_lunch + num_orders_dinner AS num_orders,\n\tnum_covers_lunch,\n\tnum_covers_dinner,\n    num_covers_lunch + num_covers_dinner AS num_covers,\n\ttake_away_lunch,\n\ttake_away_dinner,\n    take_away_lunch + take_away_dinner AS take_away,\n\ttable_lunch,\n\ttable_dinner,\n    table_lunch + table_dinner AS table,\n\tamount_lunch,\n\tamount_dinner,\n    amount_lunch + amount_dinner AS amount,\n\tdiscount_lunch,\n\tdiscount_dinner,\n    discount_lunch + discount_dinner AS discount,\n\telectronic_lunch,\n\telectronic_dinner,\n\telectronic_lunch + electronic_dinner AS electronic,\n\tcash_lunch,\n\tcash_dinner,\n\tcash_lunch + cash_dinner AS cash,\n\ttotal_lunch AS total_lunch,\n\ttotal_dinner AS total_dinner,\n    total_lunch + total_dinner AS total\nFROM vw_sales_summary\n        </select>\n\t\t<where>company_id = system.pa_current_company()</where>\n        <conditions><!-- some fields of the select query used for the where and order by clause creation -->\n            <condition code="event" description="Evento" type="int">event_id</condition>\n        </conditions>\n    </query>\n    <columns><!-- Must have a fieldName for every column of the dataset -->\n        <field_name>event</field_name>\n        <field_name>event_description</field_name>\n\t\t<field_name>start_date</field_name>\n\t\t<field_name>end_date</field_name>\n\t\t<field_name>order_date</field_name>\n\t\t<field_name>num_orders_lunch</field_name>\n\t\t<field_name>num_orders_dinner</field_name>\n\t\t<field_name>num_orders</field_name>\n\t\t<field_name>num_covers_lunch</field_name>\n\t\t<field_name>num_covers_dinner</field_name>\n\t\t<field_name>num_covers</field_name>\n\t\t<field_name>take_away_lunch</field_name>\n\t\t<field_name>take_away_dinner</field_name>\n\t\t<field_name>take_away</field_name>\n\t\t<field_name>table_lunch</field_name>\n\t\t<field_name>table_dinner</field_name>\n\t\t<field_name>table</field_name>\n\t\t<field_name>amount_lunch</field_name>\n\t\t<field_name>amount_dinner</field_name>\n\t\t<field_name>amount</field_name>\n\t\t<field_name>discount_lunch</field_name>\n\t\t<field_name>discount_dinner</field_name>\n\t\t<field_name>discount</field_name>\n\t\t<field_name>electronic_lunch</field_name>\n\t\t<field_name>electronic_dinner</field_name>\n\t\t<field_name>electronic</field_name>\n\t\t<field_name>cash_lunch</field_name>\n\t\t<field_name>cash_dinner</field_name>\n\t\t<field_name>cash</field_name>\n\t\t<field_name>total_lunch</field_name>\n\t\t<field_name>total_dinner</field_name>\n\t\t<field_name>total</field_name>\n    </columns>\n    <parameters>\n\t\t<parameter type="bool" id="print_details" default="False">Stampa dettagli giornalieri</parameter>\n    </parameters>\n    <header>\n\t\t <band>\n\t\t\t<row>\n\t\t\t\t<label width="9">Azienda:</label>\n\t\t\t\t<special width="40">company_description</special>\n\t\t\t\t<label width="6">Data:</label>\n\t\t\t\t<special width="9" align="right">print_date</special>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="64" align="center" double_height="true">STAMPA RIELIPOGO VENDITE</label>\n\t\t\t</row>\n\t\t</band>\n\t\t<band>\n\t\t\t<row>\n\t\t\t\t<label width="8">Evento:</label>\n\t\t\t\t<field width="56">event_description</field>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="6">Dal:</label>\n\t\t\t\t<field width="20">start_date</field>\n\t\t\t\t<label width="4">Al:</label>\n\t\t\t\t<field width="20">end_date</field>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="10" bold="true">Data</label>\n\t\t\t\t<label width="8" bold="true" align="right">Ordini</label>\n\t\t\t\t<label width="12" bold="true" align="right">Asporto</label>\n\t\t\t\t<label width="12" bold="true" align="right">Importo</label>\n\t\t\t\t<label width="12" bold="true" align="right">Elettronico</label>\n\t\t\t\t<label width="10" bold="true" align="right">Totale</label>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="10"></label><!-- Spacer -->\n\t\t\t\t<label width="8" bold="true" align="right">Coperti</label>\n\t\t\t\t<label width="12" bold="true" align="right">Tavolo</label>\n\t\t\t\t<label width="12" bold="true" align="right">Sconto</label>\n\t\t\t\t<label width="12" bold="true" align="right">Contante</label>\n\t\t\t</row>\n\t\t\t<line width="max"/>\n\t\t</band>\n    </header>\n    <groups>\n\t\t<group field="event" reverse="false"><!-- event group -->\n            <group_header>\n            </group_header>\n\t\t\t<group_footer>\n\t\t\t\t<band>\n\t\t\t\t\t<line width="max"/>\n\t\t\t\t\t<row>\n\t\t\t\t\t\t<label width="54" bold="true" align="right">Totale evento:</label>\n\t\t\t\t\t\t<summary width="10" function="sum" align="right" bold="true" format="currency">total</summary>\n\t\t\t\t\t</row>\n\t\t\t\t</band>\n\t\t\t</group_footer>\n\t\t</group>\n\t\t<group field="order_date" reverse="false">\n\t\t\t<group_header>\n          \t</group_header>\n            <group_footer>\n            </group_footer>\n\t\t</group>\n    </groups>\n    <details>\n\t\t<band><!-- whole day -->\n\t\t\t<row>\n\t\t\t\t<field width="10">order_date</field>\n\t\t\t\t<field width="8" align="right">num_orders</field>\n\t\t\t\t<field width="12" align="right">take_away</field>\n\t\t\t\t<field width="12" align="right">amount</field>\n\t\t\t\t<field width="12" align="right">electronic</field>\n\t\t\t\t<field width="10" align="right" bold="true">total</field>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="10"></label>\n\t\t\t\t<field width="8" align="right">num_covers</field>\n\t\t\t\t<field width="12" align="right">table</field>\n\t\t\t\t<field width="12" align="right">discount</field>\n\t\t\t\t<field width="12" align="right">cash</field>\n\t\t\t</row>\n\t\t</band>\n\t\t<band is_visible_parameter="print_details">\n\t\t\t<!-- lunch -->\n\t\t\t<row>\n\t\t\t\t<label width="10" align="right">Pranzo</label>\n\t\t\t\t<field width="8" align="right">num_orders_lunch</field>\n\t\t\t\t<field width="12" align="right">take_away_lunch</field>\n\t\t\t\t<field width="12" align="right">amount_lunch</field>\n\t\t\t\t<field width="12" align="right">electronic_lunch</field>\n\t\t\t\t<field width="10" align="right" bold="true">total_lunch</field>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="10"></label>\n\t\t\t\t<field width="8" align="right">num_covers_lunch</field>\n\t\t\t\t<field width="12" align="right">table_lunch</field>\n\t\t\t\t<field width="12" align="right">discount_lunch</field>\n\t\t\t\t<field width="12" align="right">cash_lunch</field>\n\t\t\t</row>\n\t\t\t<!-- dinner -->\n\t\t\t<row>\n\t\t\t\t<label width="10" align="right">Cena</label>\n\t\t\t\t<field width="8" align="right">num_orders_dinner</field>\n\t\t\t\t<field width="12" align="right">take_away_dinner</field>\n\t\t\t\t<field width="12" align="right">amount_dinner</field>\n\t\t\t\t<field width="12" align="right">electronic_dinner</field>\n\t\t\t\t<field width="10" align="right" bold="true">total_dinner</field>\n\t\t\t</row>\n\t\t\t<row>\n\t\t\t\t<label width="10"></label>\n\t\t\t\t<field width="8" align="right">num_covers_dinner</field>\n\t\t\t\t<field width="12" align="right">table_dinner</field>\n\t\t\t\t<field width="12" align="right">discount_dinner</field>\n\t\t\t\t<field width="12" align="right">cash_dinner</field>\n\t\t\t</row>\n\t\t</band>\n    </details>\n\t<footer>\n\t\t<band>\n\t\t\t<feed count="2"/>\n\t\t\t<row>\n\t\t\t\t<label width="64" align="center" font="b">pySagra - info@paolodestefani.it</label>\n\t\t\t</row>\n\t\t\t<cut/>\n\t\t</band>\n\t</footer>\n</report>	f
\.


--
-- TOC entry 4466 (class 0 OID 405858)
-- Dependencies: 223
-- Data for Name: settings; Type: TABLE DATA; Schema: system; Owner: pa_owner_role
--

COPY system.settings (setting, setting_value, description) FROM stdin;
app_pg_table_ts	pg_default	PostgreSQL table table space - setted on database creation
app_pg_index_ts	pg_default	PostgreSQL index table space - setted on database creation
app_pg_owner_role	pa_owner_role	PostgreSQL role that own all db object without login privilege - setted on database creation
default_system_profile	\N	New company default profile assigned to company creator and profile for system user
default_system_menu	\N	New company default menu assigned to company creator and menu for system user
clear_connection_history	\N	If not null delete connection history records older then the stated number of days
app_name	pySagra	Application name
app_description	Food stand management software	Application description
app_system_user	system	Application System Administrator
password_expire_days	180	Number of days before password expires
strong_password_required	false	If True a strong password is require
\.


--
-- TOC entry 4467 (class 0 OID 405869)
-- Dependencies: 224
-- Data for Name: version; Type: TABLE DATA; Schema: system; Owner: pa_owner_role
--

COPY system.version (major, minor, patch, tag, installed_at, description, note) FROM stdin;
1	0	0	A new world	2026-12-07 21:01:46.996+01	Null	\N
\.


--
-- TOC entry 4608 (class 0 OID 0)
-- Dependencies: 245
-- Name: cash_desk_cash_desk_id_seq; Type: SEQUENCE SET; Schema: company; Owner: pa_owner_role
--

SELECT pg_catalog.setval('company.cash_desk_cash_desk_id_seq', 1, false);


--
-- TOC entry 4609 (class 0 OID 0)
-- Dependencies: 249
-- Name: department_department_id_seq; Type: SEQUENCE SET; Schema: company; Owner: pa_owner_role
--

SELECT pg_catalog.setval('company.department_department_id_seq', 1, false);


--
-- TOC entry 4610 (class 0 OID 0)
-- Dependencies: 247
-- Name: escpos_printer_escpos_printer_id_seq; Type: SEQUENCE SET; Schema: company; Owner: pa_owner_role
--

SELECT pg_catalog.setval('company.escpos_printer_escpos_printer_id_seq', 1, false);


--
-- TOC entry 4611 (class 0 OID 0)
-- Dependencies: 265
-- Name: event_event_id_seq; Type: SEQUENCE SET; Schema: company; Owner: pa_owner_role
--

SELECT pg_catalog.setval('company.event_event_id_seq', 1, false);


--
-- TOC entry 4612 (class 0 OID 0)
-- Dependencies: 269
-- Name: inventory_inventory_id_seq; Type: SEQUENCE SET; Schema: company; Owner: pa_owner_role
--

SELECT pg_catalog.setval('company.inventory_inventory_id_seq', 1, false);


--
-- TOC entry 4613 (class 0 OID 0)
-- Dependencies: 255
-- Name: item_item_id_seq; Type: SEQUENCE SET; Schema: company; Owner: pa_owner_role
--

SELECT pg_catalog.setval('company.item_item_id_seq', 1, false);


--
-- TOC entry 4614 (class 0 OID 0)
-- Dependencies: 259
-- Name: item_part_item_part_id_seq; Type: SEQUENCE SET; Schema: company; Owner: pa_owner_role
--

SELECT pg_catalog.setval('company.item_part_item_part_id_seq', 1, false);


--
-- TOC entry 4615 (class 0 OID 0)
-- Dependencies: 257
-- Name: item_variant_item_variant_id_seq; Type: SEQUENCE SET; Schema: company; Owner: pa_owner_role
--

SELECT pg_catalog.setval('company.item_variant_item_variant_id_seq', 1, false);


--
-- TOC entry 4616 (class 0 OID 0)
-- Dependencies: 273
-- Name: numbering_numbering_id_seq; Type: SEQUENCE SET; Schema: company; Owner: pa_owner_role
--

SELECT pg_catalog.setval('company.numbering_numbering_id_seq', 1, false);


--
-- TOC entry 4617 (class 0 OID 0)
-- Dependencies: 277
-- Name: order_header_department_order_header_department_id_seq; Type: SEQUENCE SET; Schema: company; Owner: pa_owner_role
--

SELECT pg_catalog.setval('company.order_header_department_order_header_department_id_seq', 1, false);


--
-- TOC entry 4618 (class 0 OID 0)
-- Dependencies: 275
-- Name: order_header_order_header_id_seq; Type: SEQUENCE SET; Schema: company; Owner: pa_owner_role
--

SELECT pg_catalog.setval('company.order_header_order_header_id_seq', 1, false);


--
-- TOC entry 4619 (class 0 OID 0)
-- Dependencies: 281
-- Name: order_line_department_order_line_department_id_seq; Type: SEQUENCE SET; Schema: company; Owner: pa_owner_role
--

SELECT pg_catalog.setval('company.order_line_department_order_line_department_id_seq', 1, false);


--
-- TOC entry 4620 (class 0 OID 0)
-- Dependencies: 279
-- Name: order_line_order_line_id_seq; Type: SEQUENCE SET; Schema: company; Owner: pa_owner_role
--

SELECT pg_catalog.setval('company.order_line_order_line_id_seq', 1, false);


--
-- TOC entry 4621 (class 0 OID 0)
-- Dependencies: 251
-- Name: order_print_settings_order_print_settings_id_seq; Type: SEQUENCE SET; Schema: company; Owner: pa_owner_role
--

SELECT pg_catalog.setval('company.order_print_settings_order_print_settings_id_seq', 1, false);


--
-- TOC entry 4622 (class 0 OID 0)
-- Dependencies: 271
-- Name: ordered_delivered_ordered_delivered_id_seq; Type: SEQUENCE SET; Schema: company; Owner: pa_owner_role
--

SELECT pg_catalog.setval('company.ordered_delivered_ordered_delivered_id_seq', 1, false);


--
-- TOC entry 4623 (class 0 OID 0)
-- Dependencies: 263
-- Name: price_list_item_price_list_item_id_seq; Type: SEQUENCE SET; Schema: company; Owner: pa_owner_role
--

SELECT pg_catalog.setval('company.price_list_item_price_list_item_id_seq', 1, false);


--
-- TOC entry 4624 (class 0 OID 0)
-- Dependencies: 261
-- Name: price_list_price_list_id_seq; Type: SEQUENCE SET; Schema: company; Owner: pa_owner_role
--

SELECT pg_catalog.setval('company.price_list_price_list_id_seq', 1, false);


--
-- TOC entry 4625 (class 0 OID 0)
-- Dependencies: 253
-- Name: seat_map_seat_map_id_seq; Type: SEQUENCE SET; Schema: company; Owner: pa_owner_role
--

SELECT pg_catalog.setval('company.seat_map_seat_map_id_seq', 1, false);


--
-- TOC entry 4626 (class 0 OID 0)
-- Dependencies: 237
-- Name: adaptation_adaptation_id_seq; Type: SEQUENCE SET; Schema: system; Owner: pa_owner_role
--

SELECT pg_catalog.setval('system.adaptation_adaptation_id_seq', 64, true);


--
-- TOC entry 4627 (class 0 OID 0)
-- Dependencies: 239
-- Name: adaptation_settings_adaptation_settings_id_seq; Type: SEQUENCE SET; Schema: system; Owner: pa_owner_role
--

SELECT pg_catalog.setval('system.adaptation_settings_adaptation_settings_id_seq', 463, true);


--
-- TOC entry 4628 (class 0 OID 0)
-- Dependencies: 241
-- Name: adaptation_user_default_adaptation_user_default_id_seq; Type: SEQUENCE SET; Schema: system; Owner: pa_owner_role
--

SELECT pg_catalog.setval('system.adaptation_user_default_adaptation_user_default_id_seq', 1, false);


--
-- TOC entry 4629 (class 0 OID 0)
-- Dependencies: 226
-- Name: connection_history_history_id_seq; Type: SEQUENCE SET; Schema: system; Owner: pa_owner_role
--

SELECT pg_catalog.setval('system.connection_history_history_id_seq', 1, true);


--
-- TOC entry 4630 (class 0 OID 0)
-- Dependencies: 243
-- Name: python_scripting_script_id_seq; Type: SEQUENCE SET; Schema: system; Owner: pa_owner_role
--

SELECT pg_catalog.setval('system.python_scripting_script_id_seq', 1, false);


--
-- TOC entry 4631 (class 0 OID 0)
-- Dependencies: 235
-- Name: report_report_id_seq; Type: SEQUENCE SET; Schema: system; Owner: pa_owner_role
--

SELECT pg_catalog.setval('system.report_report_id_seq', 64, true);


--
-- TOC entry 4127 (class 2606 OID 406253)
-- Name: cash_desk cash_desk_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.cash_desk
    ADD CONSTRAINT cash_desk_pk PRIMARY KEY (cash_desk_id);


--
-- TOC entry 4129 (class 2606 OID 406255)
-- Name: cash_desk cash_desk_unique; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.cash_desk
    ADD CONSTRAINT cash_desk_unique UNIQUE (company_id, hostname);


--
-- TOC entry 4136 (class 2606 OID 406315)
-- Name: department department_description_unique; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.department
    ADD CONSTRAINT department_description_unique UNIQUE (company_id, description);


--
-- TOC entry 4139 (class 2606 OID 406313)
-- Name: department department_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.department
    ADD CONSTRAINT department_pk PRIMARY KEY (department_id);


--
-- TOC entry 4132 (class 2606 OID 406280)
-- Name: escpos_printer escpos_printer_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.escpos_printer
    ADD CONSTRAINT escpos_printer_pk PRIMARY KEY (escpos_printer_id);


--
-- TOC entry 4134 (class 2606 OID 406282)
-- Name: escpos_printer escpos_printer_unique; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.escpos_printer
    ADD CONSTRAINT escpos_printer_unique UNIQUE (company_id, name);


--
-- TOC entry 4176 (class 2606 OID 406618)
-- Name: event event_exclude_date_overlap_exclude; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.event
    ADD CONSTRAINT event_exclude_date_overlap_exclude EXCLUDE USING gist (int4range(company_id, company_id, '[]'::text) WITH =, tstzrange(start_date, end_date, '[]'::text) WITH &&);


--
-- TOC entry 4179 (class 2606 OID 406616)
-- Name: event event_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.event
    ADD CONSTRAINT event_pk PRIMARY KEY (event_id);


--
-- TOC entry 4185 (class 2606 OID 406795)
-- Name: inventory inventory_event_item_unique; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.inventory
    ADD CONSTRAINT inventory_event_item_unique UNIQUE (company_id, event_id, item_id);


--
-- TOC entry 4188 (class 2606 OID 406793)
-- Name: inventory inventory_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.inventory
    ADD CONSTRAINT inventory_pk PRIMARY KEY (inventory_id);


--
-- TOC entry 4154 (class 2606 OID 406448)
-- Name: item item_customer_description_unique; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.item
    ADD CONSTRAINT item_customer_description_unique UNIQUE (company_id, customer_description);


--
-- TOC entry 4156 (class 2606 OID 406446)
-- Name: item item_description_unique; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.item
    ADD CONSTRAINT item_description_unique UNIQUE (company_id, description);


--
-- TOC entry 4166 (class 2606 OID 406517)
-- Name: item_part item_part_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.item_part
    ADD CONSTRAINT item_part_pk PRIMARY KEY (item_part_id);


--
-- TOC entry 4160 (class 2606 OID 406444)
-- Name: item item_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.item
    ADD CONSTRAINT item_pk PRIMARY KEY (item_id);


--
-- TOC entry 4163 (class 2606 OID 406484)
-- Name: item_variant item_variant_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.item_variant
    ADD CONSTRAINT item_variant_pk PRIMARY KEY (item_variant_id);


--
-- TOC entry 4196 (class 2606 OID 406865)
-- Name: numbering numbering_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.numbering
    ADD CONSTRAINT numbering_pk PRIMARY KEY (numbering_id);


--
-- TOC entry 4198 (class 2606 OID 406867)
-- Name: numbering numbering_unique; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.numbering
    ADD CONSTRAINT numbering_unique UNIQUE (company_id, event_id, event_date, day_part);


--
-- TOC entry 4205 (class 2606 OID 406957)
-- Name: order_header_department order_header_department_barcode_unique; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_header_department
    ADD CONSTRAINT order_header_department_barcode_unique UNIQUE (company_id, barcode);


--
-- TOC entry 4209 (class 2606 OID 406955)
-- Name: order_header_department order_header_department_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_header_department
    ADD CONSTRAINT order_header_department_pk PRIMARY KEY (order_header_department_id);


--
-- TOC entry 4200 (class 2606 OID 406925)
-- Name: order_header order_header_docnum_unique; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_header
    ADD CONSTRAINT order_header_docnum_unique UNIQUE (event_id, order_number, stat_order_date, stat_order_day_part);


--
-- TOC entry 4203 (class 2606 OID 406923)
-- Name: order_header order_header_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_header
    ADD CONSTRAINT order_header_pk PRIMARY KEY (order_header_id);


--
-- TOC entry 4217 (class 2606 OID 407046)
-- Name: order_line_department order_line_department_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_line_department
    ADD CONSTRAINT order_line_department_pk PRIMARY KEY (order_line_department_id);


--
-- TOC entry 4213 (class 2606 OID 406999)
-- Name: order_line order_line_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_line
    ADD CONSTRAINT order_line_pk PRIMARY KEY (order_line_id);


--
-- TOC entry 4142 (class 2606 OID 406346)
-- Name: order_print_settings order_print_settings_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_print_settings
    ADD CONSTRAINT order_print_settings_pk PRIMARY KEY (order_print_settings_id);


--
-- TOC entry 4144 (class 2606 OID 406348)
-- Name: order_print_settings order_print_settings_unique; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_print_settings
    ADD CONSTRAINT order_print_settings_unique UNIQUE (company_id, hostname, print_type, department_id);


--
-- TOC entry 4191 (class 2606 OID 406826)
-- Name: ordered_delivered ordered_delivered_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.ordered_delivered
    ADD CONSTRAINT ordered_delivered_pk PRIMARY KEY (ordered_delivered_id);


--
-- TOC entry 4193 (class 2606 OID 406828)
-- Name: ordered_delivered ordered_delivered_record_unique; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.ordered_delivered
    ADD CONSTRAINT ordered_delivered_record_unique UNIQUE (company_id, event_id, event_date, day_part, item_id);


--
-- TOC entry 4172 (class 2606 OID 406576)
-- Name: price_list_item price_list_item_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.price_list_item
    ADD CONSTRAINT price_list_item_pk PRIMARY KEY (price_list_item_id);


--
-- TOC entry 4174 (class 2606 OID 406578)
-- Name: price_list_item price_list_item_unique; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.price_list_item
    ADD CONSTRAINT price_list_item_unique UNIQUE (company_id, price_list_id, item_id);


--
-- TOC entry 4169 (class 2606 OID 406550)
-- Name: price_list price_list_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.price_list
    ADD CONSTRAINT price_list_pk PRIMARY KEY (price_list_id);


--
-- TOC entry 4147 (class 2606 OID 406396)
-- Name: seat_map seat_map_grid_position_unique; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.seat_map
    ADD CONSTRAINT seat_map_grid_position_unique UNIQUE (company_id, pos_row, pos_column);


--
-- TOC entry 4150 (class 2606 OID 406392)
-- Name: seat_map seat_map_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.seat_map
    ADD CONSTRAINT seat_map_pk PRIMARY KEY (seat_map_id);


--
-- TOC entry 4152 (class 2606 OID 406394)
-- Name: seat_map seat_map_unique; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.seat_map
    ADD CONSTRAINT seat_map_unique UNIQUE (company_id, table_code);


--
-- TOC entry 4183 (class 2606 OID 406759)
-- Name: settings settings_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.settings
    ADD CONSTRAINT settings_pk PRIMARY KEY (company_id);


--
-- TOC entry 4181 (class 2606 OID 406652)
-- Name: web_order_server web_order_server_pk; Type: CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.web_order_server
    ADD CONSTRAINT web_order_server_pk PRIMARY KEY (company_id);


--
-- TOC entry 4114 (class 2606 OID 406152)
-- Name: adaptation adaptation_pk; Type: CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.adaptation
    ADD CONSTRAINT adaptation_pk PRIMARY KEY (adaptation_id);


--
-- TOC entry 4118 (class 2606 OID 406170)
-- Name: adaptation_settings adaptation_settings_pk; Type: CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.adaptation_settings
    ADD CONSTRAINT adaptation_settings_pk PRIMARY KEY (adaptation_settings_id);


--
-- TOC entry 4116 (class 2606 OID 406154)
-- Name: adaptation adaptation_unique; Type: CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.adaptation
    ADD CONSTRAINT adaptation_unique UNIQUE (type, class, description);


--
-- TOC entry 4120 (class 2606 OID 406193)
-- Name: adaptation_user_default adaptation_user_default_pk; Type: CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.adaptation_user_default
    ADD CONSTRAINT adaptation_user_default_pk PRIMARY KEY (adaptation_user_default_id);


--
-- TOC entry 4108 (class 2606 OID 406069)
-- Name: app_user_company app_user_company_pk; Type: CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.app_user_company
    ADD CONSTRAINT app_user_company_pk PRIMARY KEY (app_user_code, company_id);


--
-- TOC entry 4106 (class 2606 OID 406051)
-- Name: app_user app_user_pk; Type: CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.app_user
    ADD CONSTRAINT app_user_pk PRIMARY KEY (user_code);


--
-- TOC entry 4104 (class 2606 OID 406019)
-- Name: company company_pk; Type: CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.company
    ADD CONSTRAINT company_pk PRIMARY KEY (company_id);


--
-- TOC entry 4094 (class 2606 OID 405918)
-- Name: connection_history connection_history_pk; Type: CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.connection_history
    ADD CONSTRAINT connection_history_pk PRIMARY KEY (history_id);


--
-- TOC entry 4092 (class 2606 OID 405902)
-- Name: connection connection_pk; Type: CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.connection
    ADD CONSTRAINT connection_pk PRIMARY KEY (session_id);


--
-- TOC entry 4102 (class 2606 OID 406002)
-- Name: menu_toolbar_item menu_item_pk; Type: CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.menu_toolbar_item
    ADD CONSTRAINT menu_item_pk PRIMARY KEY (parent, child);


--
-- TOC entry 4100 (class 2606 OID 405984)
-- Name: menu_toolbar menu_toolbar_pk; Type: CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.menu_toolbar
    ADD CONSTRAINT menu_toolbar_pk PRIMARY KEY (code);


--
-- TOC entry 4098 (class 2606 OID 405961)
-- Name: profile_action profile_action_pk; Type: CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.profile_action
    ADD CONSTRAINT profile_action_pk PRIMARY KEY (profile_code, action_code);


--
-- TOC entry 4096 (class 2606 OID 405940)
-- Name: profile profile_pk; Type: CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.profile
    ADD CONSTRAINT profile_pk PRIMARY KEY (profile_code);


--
-- TOC entry 4122 (class 2606 OID 406228)
-- Name: python_scripting python_scripting_pk; Type: CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.python_scripting
    ADD CONSTRAINT python_scripting_pk PRIMARY KEY (script_id);


--
-- TOC entry 4124 (class 2606 OID 406230)
-- Name: python_scripting python_scripting_unique; Type: CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.python_scripting
    ADD CONSTRAINT python_scripting_unique UNIQUE (class_name, method_name, trigger, company_id);


--
-- TOC entry 4110 (class 2606 OID 406125)
-- Name: report report_pk; Type: CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.report
    ADD CONSTRAINT report_pk PRIMARY KEY (report_id);


--
-- TOC entry 4112 (class 2606 OID 406127)
-- Name: report report_unique; Type: CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.report
    ADD CONSTRAINT report_unique UNIQUE (print_method, report_code, l10n);


--
-- TOC entry 4088 (class 2606 OID 405865)
-- Name: settings settings_pk; Type: CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.settings
    ADD CONSTRAINT settings_pk PRIMARY KEY (setting);


--
-- TOC entry 4090 (class 2606 OID 405883)
-- Name: version version_pk; Type: CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.version
    ADD CONSTRAINT version_pk PRIMARY KEY (major, minor, patch);


--
-- TOC entry 4125 (class 1259 OID 406261)
-- Name: cash_desk_keys_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX cash_desk_keys_idx ON company.cash_desk USING btree (company_id, cash_desk_id);


--
-- TOC entry 4137 (class 1259 OID 406321)
-- Name: department_keys_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX department_keys_idx ON company.department USING btree (company_id, department_id);


--
-- TOC entry 4130 (class 1259 OID 406288)
-- Name: escpos_printer_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX escpos_printer_idx ON company.escpos_printer USING btree (company_id, escpos_printer_id);


--
-- TOC entry 4177 (class 1259 OID 406629)
-- Name: event_keys_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX event_keys_idx ON company.event USING btree (company_id, event_id, price_list_id);


--
-- TOC entry 4186 (class 1259 OID 406811)
-- Name: inventory_keys_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX inventory_keys_idx ON company.inventory USING btree (company_id, inventory_id, event_id, item_id);


--
-- TOC entry 4157 (class 1259 OID 406460)
-- Name: item_grid_position; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE UNIQUE INDEX item_grid_position ON company.item USING btree (company_id, department_id, pos_row, pos_column) WHERE (is_salable IS TRUE);


--
-- TOC entry 4158 (class 1259 OID 406459)
-- Name: item_keys_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX item_keys_idx ON company.item USING btree (company_id, item_id, department_id);


--
-- TOC entry 4164 (class 1259 OID 406533)
-- Name: item_part_keys_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX item_part_keys_idx ON company.item_part USING btree (company_id, item_part_id, item_id);


--
-- TOC entry 4161 (class 1259 OID 406495)
-- Name: item_variant_keys_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX item_variant_keys_idx ON company.item_variant USING btree (company_id, item_variant_id, item_id);


--
-- TOC entry 4194 (class 1259 OID 406878)
-- Name: numbering_keys_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX numbering_keys_idx ON company.numbering USING btree (company_id, numbering_id, event_id);


--
-- TOC entry 4206 (class 1259 OID 406973)
-- Name: order_header_department_keys_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX order_header_department_keys_idx ON company.order_header_department USING btree (company_id, order_header_department_id, order_header_id, department_id);


--
-- TOC entry 4207 (class 1259 OID 406974)
-- Name: order_header_department_order_header_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX order_header_department_order_header_idx ON company.order_header_department USING btree (order_header_id);


--
-- TOC entry 4201 (class 1259 OID 406936)
-- Name: order_header_keys_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX order_header_keys_idx ON company.order_header USING btree (company_id, order_header_id, event_id);


--
-- TOC entry 4214 (class 1259 OID 407068)
-- Name: order_line_department_header_department_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX order_line_department_header_department_idx ON company.order_line_department USING btree (order_header_department_id);


--
-- TOC entry 4215 (class 1259 OID 407067)
-- Name: order_line_department_keys_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX order_line_department_keys_idx ON company.order_line_department USING btree (company_id, order_line_department_id, order_header_department_id, event_id);


--
-- TOC entry 4210 (class 1259 OID 407015)
-- Name: order_line_keys_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX order_line_keys_idx ON company.order_line USING btree (company_id, order_line_id, order_header_id, item_id);


--
-- TOC entry 4211 (class 1259 OID 407016)
-- Name: order_line_order_header_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX order_line_order_header_idx ON company.order_line USING btree (order_header_id);


--
-- TOC entry 4140 (class 1259 OID 406364)
-- Name: order_print_settings_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX order_print_settings_idx ON company.order_print_settings USING btree (company_id, order_print_settings_id, hostname);


--
-- TOC entry 4145 (class 1259 OID 406365)
-- Name: order_print_settings_unique_no_department; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE UNIQUE INDEX order_print_settings_unique_no_department ON company.order_print_settings USING btree (company_id, hostname, print_type) WHERE (department_id IS NULL);


--
-- TOC entry 4189 (class 1259 OID 406844)
-- Name: ordered_delivered_keys_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX ordered_delivered_keys_idx ON company.ordered_delivered USING btree (company_id, ordered_delivered_id, event_id, item_id);


--
-- TOC entry 4170 (class 1259 OID 406594)
-- Name: price_list_item_keys_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX price_list_item_keys_idx ON company.price_list_item USING btree (company_id, price_list_item_id, price_list_id, item_id);


--
-- TOC entry 4167 (class 1259 OID 406556)
-- Name: price_list_keys_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX price_list_keys_idx ON company.price_list USING btree (company_id, price_list_id);


--
-- TOC entry 4148 (class 1259 OID 406402)
-- Name: seat_map_keys_idx; Type: INDEX; Schema: company; Owner: pa_owner_role
--

CREATE INDEX seat_map_keys_idx ON company.seat_map USING btree (company_id, seat_map_id);


--
-- TOC entry 4285 (class 2620 OID 406324)
-- Name: department t10_department_menu_container_check; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t10_department_menu_container_check BEFORE UPDATE OF is_menu_container ON company.department FOR EACH ROW EXECUTE FUNCTION company.department_menu_container_check();


--
-- TOC entry 4295 (class 2620 OID 406632)
-- Name: event t10_event_delete_data; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t10_event_delete_data BEFORE DELETE ON company.event FOR EACH ROW EXECUTE FUNCTION company.event_delete_data();


--
-- TOC entry 4299 (class 2620 OID 406812)
-- Name: inventory t10_inventory_balance; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t10_inventory_balance AFTER INSERT OR UPDATE OF loaded, unloaded, ordered ON company.inventory FOR EACH ROW EXECUTE FUNCTION company.inventory_balance();


--
-- TOC entry 4289 (class 2620 OID 406463)
-- Name: item t10_item_menu_department_check; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t10_item_menu_department_check BEFORE INSERT OR UPDATE OF item_type, department_id ON company.item FOR EACH ROW EXECUTE FUNCTION company.item_menu_department_check();


--
-- TOC entry 4307 (class 2620 OID 407070)
-- Name: order_line_department t10_order_line_to_inventory; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t10_order_line_to_inventory AFTER INSERT OR DELETE OR UPDATE ON company.order_line_department FOR EACH ROW EXECUTE FUNCTION company.order_line_to_inventory();


--
-- TOC entry 4302 (class 2620 OID 406937)
-- Name: order_header t10_update_numbering; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t10_update_numbering AFTER INSERT OR UPDATE ON company.order_header FOR EACH ROW EXECUTE FUNCTION company.update_numbering_table();


--
-- TOC entry 4304 (class 2620 OID 406975)
-- Name: order_header_department t10_update_order_header_department; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t10_update_order_header_department AFTER UPDATE ON company.order_header_department FOR EACH ROW EXECUTE FUNCTION company.order_header_department_update();


--
-- TOC entry 4308 (class 2620 OID 407071)
-- Name: order_line_department t20_order_line_to_ordered_delivered; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t20_order_line_to_ordered_delivered AFTER INSERT OR DELETE OR UPDATE ON company.order_line_department FOR EACH ROW EXECUTE FUNCTION company.order_line_to_ordered_delivered();


--
-- TOC entry 4283 (class 2620 OID 406262)
-- Name: cash_desk t99_update_company_user_date; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON company.cash_desk FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4286 (class 2620 OID 406322)
-- Name: department t99_update_company_user_date; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON company.department FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4284 (class 2620 OID 406289)
-- Name: escpos_printer t99_update_company_user_date; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON company.escpos_printer FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4296 (class 2620 OID 406630)
-- Name: event t99_update_company_user_date; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON company.event FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4300 (class 2620 OID 406813)
-- Name: inventory t99_update_company_user_date; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON company.inventory FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4290 (class 2620 OID 406461)
-- Name: item t99_update_company_user_date; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON company.item FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4292 (class 2620 OID 406534)
-- Name: item_part t99_update_company_user_date; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON company.item_part FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4291 (class 2620 OID 406496)
-- Name: item_variant t99_update_company_user_date; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON company.item_variant FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4301 (class 2620 OID 406879)
-- Name: numbering t99_update_company_user_date; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON company.numbering FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4303 (class 2620 OID 406938)
-- Name: order_header t99_update_company_user_date; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON company.order_header FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4305 (class 2620 OID 406976)
-- Name: order_header_department t99_update_company_user_date; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON company.order_header_department FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4306 (class 2620 OID 407017)
-- Name: order_line t99_update_company_user_date; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON company.order_line FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4309 (class 2620 OID 407069)
-- Name: order_line_department t99_update_company_user_date; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON company.order_line_department FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4287 (class 2620 OID 406366)
-- Name: order_print_settings t99_update_company_user_date; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON company.order_print_settings FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4293 (class 2620 OID 406557)
-- Name: price_list t99_update_company_user_date; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON company.price_list FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4294 (class 2620 OID 406595)
-- Name: price_list_item t99_update_company_user_date; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON company.price_list_item FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4288 (class 2620 OID 406403)
-- Name: seat_map t99_update_company_user_date; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON company.seat_map FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4298 (class 2620 OID 406765)
-- Name: settings t99_update_company_user_date; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON company.settings FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4297 (class 2620 OID 406658)
-- Name: web_order_server t99_update_company_user_date; Type: TRIGGER; Schema: company; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON company.web_order_server FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4270 (class 2620 OID 405920)
-- Name: connection t10_connection_history_autoupdate; Type: TRIGGER; Schema: system; Owner: pa_owner_role
--

CREATE TRIGGER t10_connection_history_autoupdate AFTER DELETE ON system.connection FOR EACH ROW EXECUTE FUNCTION system.update_connection_history();


--
-- TOC entry 4279 (class 2620 OID 406155)
-- Name: adaptation t99_update_company_user_date; Type: TRIGGER; Schema: system; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON system.adaptation FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4280 (class 2620 OID 406176)
-- Name: adaptation_settings t99_update_company_user_date; Type: TRIGGER; Schema: system; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON system.adaptation_settings FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4276 (class 2620 OID 406052)
-- Name: app_user t99_update_company_user_date; Type: TRIGGER; Schema: system; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON system.app_user FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4277 (class 2620 OID 406095)
-- Name: app_user_company t99_update_company_user_date; Type: TRIGGER; Schema: system; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON system.app_user_company FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4275 (class 2620 OID 406020)
-- Name: company t99_update_company_user_date; Type: TRIGGER; Schema: system; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON system.company FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4273 (class 2620 OID 405985)
-- Name: menu_toolbar t99_update_company_user_date; Type: TRIGGER; Schema: system; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON system.menu_toolbar FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4274 (class 2620 OID 406003)
-- Name: menu_toolbar_item t99_update_company_user_date; Type: TRIGGER; Schema: system; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON system.menu_toolbar_item FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4271 (class 2620 OID 405941)
-- Name: profile t99_update_company_user_date; Type: TRIGGER; Schema: system; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON system.profile FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4272 (class 2620 OID 405967)
-- Name: profile_action t99_update_company_user_date; Type: TRIGGER; Schema: system; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON system.profile_action FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4282 (class 2620 OID 406236)
-- Name: python_scripting t99_update_company_user_date; Type: TRIGGER; Schema: system; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON system.python_scripting FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4278 (class 2620 OID 406128)
-- Name: report t99_update_company_user_date; Type: TRIGGER; Schema: system; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date BEFORE INSERT OR UPDATE ON system.report FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4281 (class 2620 OID 406204)
-- Name: adaptation_user_default t99_update_company_user_date_trg; Type: TRIGGER; Schema: system; Owner: pa_owner_role
--

CREATE TRIGGER t99_update_company_user_date_trg BEFORE INSERT OR UPDATE ON system.adaptation_user_default FOR EACH ROW EXECUTE FUNCTION system.update_company_user_date();


--
-- TOC entry 4228 (class 2606 OID 406256)
-- Name: cash_desk cash_desk_company_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.cash_desk
    ADD CONSTRAINT cash_desk_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4230 (class 2606 OID 406316)
-- Name: department department_company_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.department
    ADD CONSTRAINT department_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4229 (class 2606 OID 406283)
-- Name: escpos_printer escpos_printer_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.escpos_printer
    ADD CONSTRAINT escpos_printer_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4246 (class 2606 OID 406619)
-- Name: event event_company_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.event
    ADD CONSTRAINT event_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4247 (class 2606 OID 406624)
-- Name: event event_price_list_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.event
    ADD CONSTRAINT event_price_list_fk FOREIGN KEY (price_list_id) REFERENCES company.price_list(price_list_id) ON DELETE SET NULL;


--
-- TOC entry 4250 (class 2606 OID 406796)
-- Name: inventory inventory_company_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.inventory
    ADD CONSTRAINT inventory_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4251 (class 2606 OID 406801)
-- Name: inventory inventory_event_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.inventory
    ADD CONSTRAINT inventory_event_fk FOREIGN KEY (event_id) REFERENCES company.event(event_id) ON DELETE CASCADE;


--
-- TOC entry 4252 (class 2606 OID 406806)
-- Name: inventory inventory_item_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.inventory
    ADD CONSTRAINT inventory_item_fk FOREIGN KEY (item_id) REFERENCES company.item(item_id);


--
-- TOC entry 4235 (class 2606 OID 406449)
-- Name: item item_company_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.item
    ADD CONSTRAINT item_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4236 (class 2606 OID 406454)
-- Name: item item_department_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.item
    ADD CONSTRAINT item_department_fk FOREIGN KEY (department_id) REFERENCES company.department(department_id);


--
-- TOC entry 4239 (class 2606 OID 406518)
-- Name: item_part item_part_company_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.item_part
    ADD CONSTRAINT item_part_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4240 (class 2606 OID 406523)
-- Name: item_part item_part_item_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.item_part
    ADD CONSTRAINT item_part_item_fk FOREIGN KEY (item_id) REFERENCES company.item(item_id) ON DELETE CASCADE;


--
-- TOC entry 4241 (class 2606 OID 406528)
-- Name: item_part item_part_part_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.item_part
    ADD CONSTRAINT item_part_part_fk FOREIGN KEY (part_id) REFERENCES company.item(item_id);


--
-- TOC entry 4237 (class 2606 OID 406485)
-- Name: item_variant item_variant_company_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.item_variant
    ADD CONSTRAINT item_variant_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4238 (class 2606 OID 406490)
-- Name: item_variant item_variant_item_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.item_variant
    ADD CONSTRAINT item_variant_item_fk FOREIGN KEY (item_id) REFERENCES company.item(item_id) ON DELETE CASCADE;


--
-- TOC entry 4256 (class 2606 OID 406868)
-- Name: numbering numbering_company_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.numbering
    ADD CONSTRAINT numbering_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4257 (class 2606 OID 406873)
-- Name: numbering numbering_event_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.numbering
    ADD CONSTRAINT numbering_event_fk FOREIGN KEY (event_id) REFERENCES company.event(event_id) ON DELETE CASCADE;


--
-- TOC entry 4258 (class 2606 OID 406926)
-- Name: order_header order_header_company_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_header
    ADD CONSTRAINT order_header_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4260 (class 2606 OID 406958)
-- Name: order_header_department order_header_department_company_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_header_department
    ADD CONSTRAINT order_header_department_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4261 (class 2606 OID 406968)
-- Name: order_header_department order_header_department_department_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_header_department
    ADD CONSTRAINT order_header_department_department_fk FOREIGN KEY (department_id) REFERENCES company.department(department_id);


--
-- TOC entry 4262 (class 2606 OID 406963)
-- Name: order_header_department order_header_department_header_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_header_department
    ADD CONSTRAINT order_header_department_header_fk FOREIGN KEY (order_header_id) REFERENCES company.order_header(order_header_id) ON DELETE CASCADE;


--
-- TOC entry 4259 (class 2606 OID 406931)
-- Name: order_header order_header_event_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_header
    ADD CONSTRAINT order_header_event_fk FOREIGN KEY (event_id) REFERENCES company.event(event_id) ON DELETE CASCADE;


--
-- TOC entry 4263 (class 2606 OID 407005)
-- Name: order_line order_line_company_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_line
    ADD CONSTRAINT order_line_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4266 (class 2606 OID 407052)
-- Name: order_line_department order_line_department_company_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_line_department
    ADD CONSTRAINT order_line_department_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4267 (class 2606 OID 407057)
-- Name: order_line_department order_line_department_event_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_line_department
    ADD CONSTRAINT order_line_department_event_fk FOREIGN KEY (event_id) REFERENCES company.event(event_id) ON DELETE CASCADE;


--
-- TOC entry 4268 (class 2606 OID 407047)
-- Name: order_line_department order_line_department_header_department_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_line_department
    ADD CONSTRAINT order_line_department_header_department_fk FOREIGN KEY (order_header_department_id) REFERENCES company.order_header_department(order_header_department_id) ON DELETE CASCADE;


--
-- TOC entry 4269 (class 2606 OID 407062)
-- Name: order_line_department order_line_department_item_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_line_department
    ADD CONSTRAINT order_line_department_item_fk FOREIGN KEY (item_id) REFERENCES company.item(item_id);


--
-- TOC entry 4264 (class 2606 OID 407000)
-- Name: order_line order_line_header_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_line
    ADD CONSTRAINT order_line_header_fk FOREIGN KEY (order_header_id) REFERENCES company.order_header(order_header_id) ON DELETE CASCADE;


--
-- TOC entry 4265 (class 2606 OID 407010)
-- Name: order_line order_line_item_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_line
    ADD CONSTRAINT order_line_item_fk FOREIGN KEY (item_id) REFERENCES company.item(item_id);


--
-- TOC entry 4231 (class 2606 OID 406349)
-- Name: order_print_settings order_print_settings_company_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_print_settings
    ADD CONSTRAINT order_print_settings_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4232 (class 2606 OID 406354)
-- Name: order_print_settings order_print_settings_department_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_print_settings
    ADD CONSTRAINT order_print_settings_department_fk FOREIGN KEY (department_id) REFERENCES company.department(department_id) ON DELETE CASCADE;


--
-- TOC entry 4233 (class 2606 OID 406359)
-- Name: order_print_settings order_print_settings_escpos_printer_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.order_print_settings
    ADD CONSTRAINT order_print_settings_escpos_printer_fk FOREIGN KEY (escpos_printer) REFERENCES company.escpos_printer(escpos_printer_id) ON DELETE SET NULL;


--
-- TOC entry 4253 (class 2606 OID 406829)
-- Name: ordered_delivered ordered_delivered_company_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.ordered_delivered
    ADD CONSTRAINT ordered_delivered_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4254 (class 2606 OID 406834)
-- Name: ordered_delivered ordered_delivered_event_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.ordered_delivered
    ADD CONSTRAINT ordered_delivered_event_fk FOREIGN KEY (event_id) REFERENCES company.event(event_id) ON DELETE CASCADE;


--
-- TOC entry 4255 (class 2606 OID 406839)
-- Name: ordered_delivered ordered_delivered_item_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.ordered_delivered
    ADD CONSTRAINT ordered_delivered_item_fk FOREIGN KEY (item_id) REFERENCES company.item(item_id) ON DELETE CASCADE;


--
-- TOC entry 4242 (class 2606 OID 406551)
-- Name: price_list price_list_company_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.price_list
    ADD CONSTRAINT price_list_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4243 (class 2606 OID 406579)
-- Name: price_list_item price_list_item_company_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.price_list_item
    ADD CONSTRAINT price_list_item_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4244 (class 2606 OID 406589)
-- Name: price_list_item price_list_item_item_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.price_list_item
    ADD CONSTRAINT price_list_item_item_fk FOREIGN KEY (item_id) REFERENCES company.item(item_id) ON DELETE CASCADE;


--
-- TOC entry 4245 (class 2606 OID 406584)
-- Name: price_list_item price_list_item_price_list_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.price_list_item
    ADD CONSTRAINT price_list_item_price_list_fk FOREIGN KEY (price_list_id) REFERENCES company.price_list(price_list_id) ON DELETE CASCADE;


--
-- TOC entry 4234 (class 2606 OID 406397)
-- Name: seat_map seat_map_company_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.seat_map
    ADD CONSTRAINT seat_map_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4249 (class 2606 OID 406760)
-- Name: settings settings_company_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.settings
    ADD CONSTRAINT settings_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4248 (class 2606 OID 406653)
-- Name: web_order_server web_order_server_company_fk; Type: FK CONSTRAINT; Schema: company; Owner: pa_owner_role
--

ALTER TABLE ONLY company.web_order_server
    ADD CONSTRAINT web_order_server_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4224 (class 2606 OID 406171)
-- Name: adaptation_settings adaptation_settings_adaptation_fk; Type: FK CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.adaptation_settings
    ADD CONSTRAINT adaptation_settings_adaptation_fk FOREIGN KEY (adaptation_id) REFERENCES system.adaptation(adaptation_id) ON DELETE CASCADE;


--
-- TOC entry 4225 (class 2606 OID 406199)
-- Name: adaptation_user_default adaptation_user_default_adaptation_fk; Type: FK CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.adaptation_user_default
    ADD CONSTRAINT adaptation_user_default_adaptation_fk FOREIGN KEY (adaptation_id) REFERENCES system.adaptation(adaptation_id) ON DELETE CASCADE;


--
-- TOC entry 4226 (class 2606 OID 406194)
-- Name: adaptation_user_default adaptation_user_default_app_user_fk; Type: FK CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.adaptation_user_default
    ADD CONSTRAINT adaptation_user_default_app_user_fk FOREIGN KEY (app_user_code) REFERENCES system.app_user(user_code) ON DELETE CASCADE;


--
-- TOC entry 4219 (class 2606 OID 406075)
-- Name: app_user_company app_user_company_company_fk; Type: FK CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.app_user_company
    ADD CONSTRAINT app_user_company_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


--
-- TOC entry 4220 (class 2606 OID 406085)
-- Name: app_user_company app_user_company_menu_fk; Type: FK CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.app_user_company
    ADD CONSTRAINT app_user_company_menu_fk FOREIGN KEY (menu_code) REFERENCES system.menu_toolbar(code) ON DELETE CASCADE;


--
-- TOC entry 4221 (class 2606 OID 406080)
-- Name: app_user_company app_user_company_profile_fk; Type: FK CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.app_user_company
    ADD CONSTRAINT app_user_company_profile_fk FOREIGN KEY (profile_code) REFERENCES system.profile(profile_code) ON DELETE CASCADE;


--
-- TOC entry 4222 (class 2606 OID 406090)
-- Name: app_user_company app_user_company_toolbar_fk; Type: FK CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.app_user_company
    ADD CONSTRAINT app_user_company_toolbar_fk FOREIGN KEY (toolbar_code) REFERENCES system.menu_toolbar(code) ON DELETE CASCADE;


--
-- TOC entry 4223 (class 2606 OID 406070)
-- Name: app_user_company app_user_company_user_fk; Type: FK CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.app_user_company
    ADD CONSTRAINT app_user_company_user_fk FOREIGN KEY (app_user_code) REFERENCES system.app_user(user_code) ON DELETE CASCADE;


--
-- TOC entry 4218 (class 2606 OID 405962)
-- Name: profile_action profile_action_profile_fk; Type: FK CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.profile_action
    ADD CONSTRAINT profile_action_profile_fk FOREIGN KEY (profile_code) REFERENCES system.profile(profile_code) ON DELETE CASCADE;


--
-- TOC entry 4227 (class 2606 OID 406231)
-- Name: python_scripting python_scripting_company_fk; Type: FK CONSTRAINT; Schema: system; Owner: pa_owner_role
--

ALTER TABLE ONLY system.python_scripting
    ADD CONSTRAINT python_scripting_company_fk FOREIGN KEY (company_id) REFERENCES system.company(company_id) ON DELETE CASCADE;


-- Completed on 2026-12-07 21:11:54 CET

--
-- PostgreSQL database dump complete
--

\unrestrict cCUihrNBYhZwoLsdfYhl57QwlnQctaBM0kuFL2elRKm22kzT8T96gGRZad4azGd

