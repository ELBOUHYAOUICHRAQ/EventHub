
-- EventHub - Database Initialization
-- Author: Ichraq Elbouhyaoui

\set ON_ERROR_STOP on

\getenv event_password EVENT_DB_PASSWORD
\getenv booking_password BOOKING_DB_PASSWORD
\getenv payment_password PAYMENT_DB_PASSWORD
\getenv query_password QUERY_DB_PASSWORD

-- Event Service

CREATE USER event_user
WITH PASSWORD :'event_password';

CREATE DATABASE event_db
OWNER event_user;

REVOKE CONNECT ON DATABASE event_db FROM PUBLIC;
GRANT CONNECT ON DATABASE event_db TO event_user;

-- Booking Service

CREATE USER booking_user
WITH PASSWORD :'booking_password';

CREATE DATABASE booking_db
OWNER booking_user;

REVOKE CONNECT ON DATABASE booking_db FROM PUBLIC;
GRANT CONNECT ON DATABASE booking_db TO booking_user;

-- Payment Service

CREATE USER payment_user
WITH PASSWORD :'payment_password';

CREATE DATABASE payment_db
OWNER payment_user;

REVOKE CONNECT ON DATABASE payment_db FROM PUBLIC;
GRANT CONNECT ON DATABASE payment_db TO payment_user;

-- Query Service

CREATE USER query_user
WITH PASSWORD :'query_password';

CREATE DATABASE query_db
OWNER query_user;

REVOKE CONNECT ON DATABASE query_db FROM PUBLIC;
GRANT CONNECT ON DATABASE query_db TO query_user;
