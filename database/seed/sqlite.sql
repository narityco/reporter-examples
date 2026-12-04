CREATE TABLE "ORDERS" (
    "ID" TEXT PRIMARY KEY,
    "CUSTOMER" TEXT NOT NULL,
    "AMOUNT" NUMERIC NOT NULL
);

INSERT INTO "ORDERS" ("ID", "CUSTOMER", "AMOUNT") VALUES
    ('ORD-1001', 'Example Orchard', 125.00),
    ('ORD-1002', 'Sample Workshop', 79.50),
    ('ORD-1003', 'Demo Bakery', 240.00);
