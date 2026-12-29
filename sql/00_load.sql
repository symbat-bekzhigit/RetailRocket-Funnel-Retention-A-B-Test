CREATE OR REPLACE TABLE events AS
SELECT epoch_ms("timestamp") AS event_ts, visitorid, event, itemid, transactionid
FROM read_csv('data/raw/events.csv');

CREATE OR REPLACE TABLE item_properties AS
SELECT epoch_ms("timestamp") AS valid_from, itemid, property, value
FROM read_csv('data/raw/item_properties_part*.csv', types={'value': 'VARCHAR'});

CREATE OR REPLACE TABLE category_tree AS
SELECT * FROM read_csv('data/raw/category_tree.csv');

SELECT event, count(*) AS n FROM events GROUP BY event ORDER BY n DESC;