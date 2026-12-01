CREATE TABLE IF NOT EXISTS products (
    id SERIAL PRIMARY KEY,
    name TEXT NOT NULL,
    price DECIMAL(10, 2) NOT NULL
);

CREATE TABLE IF NOT EXISTS stock (
    product_id INTEGER PRIMARY KEY REFERENCES products(id),
    quantity INTEGER NOT NULL CHECK (quantity >= 0)
);

CREATE TABLE IF NOT EXISTS orders (
    id SERIAL PRIMARY KEY,
    product_id INTEGER REFERENCES products(id),
    quantity INTEGER NOT NULL,
    total DECIMAL(10, 2) NOT NULL,
    created_at TIMESTAMP DEFAULT NOW()
);

-- Seed initial products
INSERT INTO products (name, price) VALUES
    ('Keyboard', 4500.00),
    ('Mouse', 1800.00),
    ('Monitor', 32000.00);

-- Seed initial stock (20, 50, and 5)
INSERT INTO stock (product_id, quantity) VALUES
    (1, 20),
    (2, 50),
    (3, 5);
