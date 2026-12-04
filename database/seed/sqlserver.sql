SELECT [ID], [CUSTOMER], [AMOUNT]
INTO [ORDERS]
FROM (VALUES
    (CAST('ORD-1001' AS nvarchar(20)), CAST('Example Orchard' AS nvarchar(100)), CAST(125.00 AS decimal(12, 2))),
    (CAST('ORD-1002' AS nvarchar(20)), CAST('Sample Workshop' AS nvarchar(100)), CAST(79.50 AS decimal(12, 2))),
    (CAST('ORD-1003' AS nvarchar(20)), CAST('Demo Bakery' AS nvarchar(100)), CAST(240.00 AS decimal(12, 2)))
) AS [sample] ([ID], [CUSTOMER], [AMOUNT]);
