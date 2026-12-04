CREATE TABLE "ORDERS" AS
SELECT CAST('ORD-1001' AS varchar(20)) AS "ID",
       CAST('Example Orchard' AS varchar(100)) AS "CUSTOMER",
       CAST(125.00 AS numeric(12, 2)) AS "AMOUNT"
UNION ALL
SELECT CAST('ORD-1002' AS varchar(20)), CAST('Sample Workshop' AS varchar(100)), CAST(79.50 AS numeric(12, 2))
UNION ALL
SELECT CAST('ORD-1003' AS varchar(20)), CAST('Demo Bakery' AS varchar(100)), CAST(240.00 AS numeric(12, 2));
