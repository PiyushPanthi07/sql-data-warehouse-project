/*
=============================================================
Create Datasets (BigQuery version of init_database.sql)
=============================================================
Script Purpose:
    BigQuery has no separate "database" object: your Google Cloud PROJECT plays
    that role, and SQL Server schemas become BigQuery DATASETS.
    This script creates the three datasets of the warehouse: bronze, silver, gold.

Before running:
    - Select the project you want to use in the BigQuery console
      (or pass --project_id to the bq CLI).
    - The dataset location must match the location of the Cloud Storage bucket
      that holds the CSV files. 'US' is used below; change it everywhere if needed.

Differences from the SQL Server script:
    - SQL Server dropped and recreated the whole database. Here the datasets are
      created only if missing. To start from scratch, uncomment the DROP lines.
      WARNING: DROP SCHEMA ... CASCADE permanently deletes every table and view
      inside the dataset.
=============================================================
*/

-- Optional full reset (permanently deletes the datasets and everything in them)
-- DROP SCHEMA IF EXISTS gold CASCADE;
-- DROP SCHEMA IF EXISTS silver CASCADE;
-- DROP SCHEMA IF EXISTS bronze CASCADE;

CREATE SCHEMA IF NOT EXISTS bronze OPTIONS (location = 'US');
CREATE SCHEMA IF NOT EXISTS silver OPTIONS (location = 'US');
CREATE SCHEMA IF NOT EXISTS gold   OPTIONS (location = 'US');
