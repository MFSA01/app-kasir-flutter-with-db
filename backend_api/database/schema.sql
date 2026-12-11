-- ============================================================
-- Kasir Toko - Skema Database MySQL
-- Jalankan file ini di Laragon (HeidiSQL / phpMyAdmin / CLI).
-- ============================================================

CREATE DATABASE IF NOT EXISTS kasir_toko CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE kasir_toko;

CREATE TABLE IF NOT EXISTS admins (
    id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    username VARCHAR(50) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    api_token VARCHAR(128) NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS store_settings (
    id INT PRIMARY KEY DEFAULT 1,
    store_name VARCHAR(120) NOT NULL DEFAULT 'Toko Kelontong',
    store_address TEXT NULL,
    store_phone VARCHAR(30) NULL,
    receipt_footer VARCHAR(255) DEFAULT 'Terima kasih telah berbelanja!',
    default_tax_percent DECIMAL(5,2) NOT NULL DEFAULT 0.00,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS categories (
    id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS products (
    id INT AUTO_INCREMENT PRIMARY KEY,
    category_id INT NULL,
    name VARCHAR(150) NOT NULL,
    description TEXT NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_products_category FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS product_variants (
    id INT AUTO_INCREMENT PRIMARY KEY,
    product_id INT NOT NULL,
    variant_name VARCHAR(100) NOT NULL DEFAULT 'Standar',
    sku VARCHAR(60) NULL,
    cost_price DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    sell_price DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    stock INT NOT NULL DEFAULT 0,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_variants_product FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS transactions (
    id INT AUTO_INCREMENT PRIMARY KEY,
    invoice_number VARCHAR(40) NOT NULL UNIQUE,
    admin_id INT NOT NULL,
    subtotal DECIMAL(15,2) NOT NULL,
    discount_type ENUM('none', 'nominal', 'percent') NOT NULL DEFAULT 'none',
    discount_value DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    discount_amount DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    tax_percent DECIMAL(5,2) NOT NULL DEFAULT 0.00,
    tax_amount DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    grand_total DECIMAL(15,2) NOT NULL,
    total_cost DECIMAL(15,2) NOT NULL,
    total_profit DECIMAL(15,2) NOT NULL,
    payment_method ENUM('cash', 'qris', 'transfer') NOT NULL,
    cash_received DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    change_amount DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_transactions_created_at (created_at),
    CONSTRAINT fk_transactions_admin FOREIGN KEY (admin_id) REFERENCES admins(id)
);

CREATE TABLE IF NOT EXISTS transaction_items (
    id INT AUTO_INCREMENT PRIMARY KEY,
    transaction_id INT NOT NULL,
    product_variant_id INT NULL,
    product_name_snapshot VARCHAR(150) NOT NULL,
    variant_name_snapshot VARCHAR(100) NOT NULL,
    qty INT NOT NULL,
    cost_price_snapshot DECIMAL(15,2) NOT NULL,
    sell_price_snapshot DECIMAL(15,2) NOT NULL,
    subtotal DECIMAL(15,2) NOT NULL,
    profit DECIMAL(15,2) NOT NULL,
    CONSTRAINT fk_items_transaction FOREIGN KEY (transaction_id) REFERENCES transactions(id) ON DELETE CASCADE,
    CONSTRAINT fk_items_variant FOREIGN KEY (product_variant_id) REFERENCES product_variants(id) ON DELETE SET NULL
);

-- ============================================================
-- SEED DATA
-- ============================================================

-- Admin default: username "admin", password "admin123"
INSERT INTO admins (name, username, password_hash)
VALUES ('Administrator', 'admin', '$2y$10$UHxZjyWpxG0WXIgrDzfomOiZ3UZybrnhOrvXCYmLPZytDY7mylGqq')
ON DUPLICATE KEY UPDATE username = username;

-- Pengaturan toko default
INSERT INTO store_settings (id, store_name, store_address, store_phone, receipt_footer, default_tax_percent)
VALUES (1, 'Toko Kelontong', 'Jl. Contoh No. 1', '081234567890', 'Terima kasih telah berbelanja!', 0.00)
ON DUPLICATE KEY UPDATE store_name = store_name;

-- Contoh kategori
INSERT INTO categories (name) VALUES
    ('Sembako'),
    ('Minuman'),
    ('Snack'),
    ('Kebutuhan Rumah')
ON DUPLICATE KEY UPDATE name = name;
