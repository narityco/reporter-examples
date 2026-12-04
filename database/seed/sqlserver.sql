CREATE TABLE [ORDERS] (
    [ID] nvarchar(20) PRIMARY KEY,
    [CUSTOMER] nvarchar(100) NOT NULL,
    [AMOUNT] decimal(12, 2) NOT NULL
);

INSERT INTO [ORDERS] ([ID], [CUSTOMER], [AMOUNT]) VALUES
    ('ORD-1001', 'Example Orchard', 125.00),
    ('ORD-1002', 'Sample Workshop', 79.50),
    ('ORD-1003', 'Demo Bakery', 240.00);
