CREATE SCHEMA shop;

-- O limite superior exclui NaN e mantém todos os valores em reais.
CREATE DOMAIN shop.money_brl AS numeric(12,2)
    CHECK (VALUE BETWEEN 0 AND 9999999999.99);

CREATE TABLE shop.customer (
    customer_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name text NOT NULL CHECK (btrim(name) <> ''),
    email text NOT NULL UNIQUE CHECK (email = lower(email) AND email LIKE '_%@_%._%'),
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE shop.address (
    address_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    customer_id bigint NOT NULL REFERENCES shop.customer ON DELETE RESTRICT,
    street text NOT NULL CHECK (btrim(street) <> ''),
    city text NOT NULL CHECK (btrim(city) <> ''),
    state char(2) NOT NULL CHECK (state ~ '^[A-Z]{2}$'),
    postal_code char(8) NOT NULL CHECK (postal_code ~ '^[0-9]{8}$'),
    UNIQUE (customer_id, address_id)
);

CREATE TABLE shop.category (
    category_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    parent_id bigint REFERENCES shop.category ON DELETE RESTRICT,
    name text NOT NULL CHECK (btrim(name) <> ''),
    UNIQUE NULLS NOT DISTINCT (parent_id, name),
    -- Cada pai precisa existir e ter ID menor, o que impede ciclos.
    CHECK (parent_id < category_id)
);

CREATE TABLE shop.product (
    product_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    category_id bigint NOT NULL REFERENCES shop.category ON DELETE RESTRICT,
    sku text NOT NULL UNIQUE CHECK (sku ~ '^[A-Z0-9-]+$'),
    name text NOT NULL CHECK (btrim(name) <> ''),
    list_price shop.money_brl NOT NULL CHECK (list_price > 0),
    unit_cost shop.money_brl NOT NULL,
    stock_on_hand integer NOT NULL DEFAULT 0 CHECK (stock_on_hand >= 0),
    reorder_point integer NOT NULL DEFAULT 5 CHECK (reorder_point >= 0),
    active boolean NOT NULL DEFAULT true
);

CREATE TABLE shop.supplier (
    supplier_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code text NOT NULL UNIQUE CHECK (btrim(code) <> ''),
    name text NOT NULL CHECK (btrim(name) <> '')
);

CREATE TABLE shop.supplier_product (
    supplier_id bigint REFERENCES shop.supplier ON DELETE RESTRICT,
    product_id bigint REFERENCES shop.product ON DELETE RESTRICT,
    quoted_cost shop.money_brl NOT NULL,
    lead_days smallint NOT NULL CHECK (lead_days BETWEEN 1 AND 365),
    PRIMARY KEY (supplier_id, product_id)
);

CREATE TABLE shop.sales_order (
    order_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    customer_id bigint NOT NULL,
    address_id bigint NOT NULL,
    ordered_at timestamptz NOT NULL DEFAULT now(),
    status text NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'paid', 'shipped', 'cancelled')),
    FOREIGN KEY (customer_id, address_id)
        REFERENCES shop.address (customer_id, address_id) ON DELETE RESTRICT
);

CREATE TABLE shop.order_item (
    order_id bigint REFERENCES shop.sales_order ON DELETE RESTRICT,
    product_id bigint REFERENCES shop.product ON DELETE RESTRICT,
    quantity integer NOT NULL CHECK (quantity > 0),
    unit_price shop.money_brl NOT NULL CHECK (unit_price > 0),
    unit_cost shop.money_brl NOT NULL,
    PRIMARY KEY (order_id, product_id)
);

CREATE TABLE shop.payment (
    payment_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_id bigint NOT NULL REFERENCES shop.sales_order ON DELETE RESTRICT,
    reference text NOT NULL UNIQUE CHECK (btrim(reference) <> ''),
    amount shop.money_brl NOT NULL CHECK (amount > 0),
    method text NOT NULL CHECK (method IN ('pix', 'card', 'boleto')),
    status text NOT NULL CHECK (status IN ('captured', 'failed')),
    recorded_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX payment_one_capture
    ON shop.payment (order_id) WHERE status = 'captured';

CREATE TABLE shop.stock_movement (
    movement_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_id bigint NOT NULL REFERENCES shop.product ON DELETE RESTRICT,
    order_id bigint,
    kind text NOT NULL,
    delta integer NOT NULL,
    moved_at timestamptz NOT NULL DEFAULT now(),
    FOREIGN KEY (order_id, product_id)
        REFERENCES shop.order_item ON DELETE RESTRICT,
    CHECK ((kind = 'receipt' AND order_id IS NULL AND delta > 0)
        OR (kind = 'sale' AND order_id IS NOT NULL AND delta < 0)
        OR (kind = 'return' AND order_id IS NOT NULL AND delta > 0)),
    UNIQUE (order_id, product_id, kind)
);

CREATE TABLE shop.delivery (
    order_id bigint PRIMARY KEY REFERENCES shop.sales_order ON DELETE RESTRICT,
    tracking_code text NOT NULL UNIQUE CHECK (btrim(tracking_code) <> ''),
    shipped_at timestamptz NOT NULL DEFAULT now(),
    delivered_at timestamptz CHECK (delivered_at >= shipped_at)
);
