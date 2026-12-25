-- Test table for the risk check (backlog task 4). It is not part of the model,
-- so it stays out of gold and of the data contract. Safe to run again.
IF SCHEMA_ID('stg') IS NULL EXEC('CREATE SCHEMA stg');

IF OBJECT_ID('stg.connection_check') IS NULL
    CREATE TABLE stg.connection_check (
        check_id tinyint NOT NULL CONSTRAINT pk_connection_check PRIMARY KEY,
        checked_at_utc datetime2(0) NOT NULL
    );
