-- 1. Tabel Profil Staf (Terhubung dengan sistem PIN harian)
CREATE TABLE IF NOT EXISTS public.staff_profiles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid (),
    name VARCHAR(100) NOT NULL,
    pin_code VARCHAR(6) NOT NULL,
    role VARCHAR(20) NOT NULL CHECK (
        role IN (
            'admin',
            'manager',
            'cashier',
            'kitchen'
        )
    ),
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 2. Tabel Kategori Menu
CREATE TABLE IF NOT EXISTS public.categories (
    id SERIAL PRIMARY KEY,
    name VARCHAR(50) NOT NULL,
    sort_order INT DEFAULT 0
);

-- 3. Tabel Menu Produk
CREATE TABLE IF NOT EXISTS public.menus (
    id SERIAL PRIMARY KEY,
    category_id INT REFERENCES public.categories (id) ON DELETE SET NULL,
    name VARCHAR(100) NOT NULL,
    description TEXT,
    price NUMERIC(12, 2) NOT NULL,
    image_url TEXT,
    kitchen_station VARCHAR(30) DEFAULT 'kitchen' CHECK (
        kitchen_station IN ('kitchen', 'bar', 'pastry')
    ),
    is_available BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 4. Tabel Meja Restoran
CREATE TABLE IF NOT EXISTS public.restaurant_tables (
    id SERIAL PRIMARY KEY,
    table_number VARCHAR(20) NOT NULL UNIQUE,
    area VARCHAR(50) DEFAULT 'Indoor',
    capacity INT DEFAULT 4,
    status VARCHAR(20) DEFAULT 'available' CHECK (
        status IN (
            'available',
            'occupied',
            'billed'
        )
    )
);

-- 5. Tabel Shift Kasir (Buka / Tutup Kasir)
CREATE TABLE IF NOT EXISTS public.cashier_shifts (
    id SERIAL PRIMARY KEY,
    cashier_id UUID REFERENCES public.staff_profiles (id),
    opened_at TIMESTAMPTZ DEFAULT NOW(),
    closed_at TIMESTAMPTZ,
    opening_cash NUMERIC(12, 2) NOT NULL DEFAULT 0,
    closing_cash_system NUMERIC(12, 2),
    closing_cash_actual NUMERIC(12, 2),
    status VARCHAR(20) DEFAULT 'open' CHECK (status IN ('open', 'closed'))
);

-- 6. Tabel Header Pesanan
CREATE TABLE IF NOT EXISTS public.orders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid (),
    invoice_number VARCHAR(30) NOT NULL UNIQUE,
    shift_id INT REFERENCES public.cashier_shifts (id),
    table_id INT REFERENCES public.restaurant_tables (id) ON DELETE SET NULL,
    customer_name VARCHAR(100) DEFAULT 'Pelanggan Umum',
    order_type VARCHAR(20) NOT NULL CHECK (
        order_type IN (
            'dine_in',
            'take_away',
            'qr_order'
        )
    ),
    order_status VARCHAR(20) DEFAULT 'cooking' CHECK (
        order_status IN (
            'pending',
            'cooking',
            'ready',
            'completed',
            'cancelled'
        )
    ),
    payment_status VARCHAR(20) DEFAULT 'unpaid' CHECK (
        payment_status IN ('unpaid', 'paid')
    ),
    payment_method VARCHAR(30),
    subtotal NUMERIC(12, 2) NOT NULL DEFAULT 0,
    tax_amount NUMERIC(12, 2) NOT NULL DEFAULT 0,
    discount_amount NUMERIC(12, 2) NOT NULL DEFAULT 0,
    grand_total NUMERIC(12, 2) NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 7. Tabel Detail Item Pesanan (Jembatan POS & Kitchen)
CREATE TABLE IF NOT EXISTS public.order_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid (),
    order_id UUID REFERENCES public.orders (id) ON DELETE CASCADE,
    menu_id INT REFERENCES public.menus (id),
    menu_name VARCHAR(100) NOT NULL,
    kitchen_station VARCHAR(30) DEFAULT 'kitchen',
    quantity INT NOT NULL DEFAULT 1,
    unit_price NUMERIC(12, 2) NOT NULL,
    notes TEXT,
    item_status VARCHAR(20) DEFAULT 'cooking' CHECK (
        item_status IN ('cooking', 'ready')
    ),
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 8. Tabel Activity Logs (Audit Keamanan Void/Diskon)
CREATE TABLE IF NOT EXISTS public.activity_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid (),
    staff_id UUID REFERENCES public.staff_profiles (id),
    authorized_by UUID REFERENCES public.staff_profiles (id),
    action_type VARCHAR(50) NOT NULL,
    description TEXT NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Aktifkan Supabase Realtime
ALTER PUBLICATION supabase_realtime
ADD TABLE public.orders,
public.order_items,
public.restaurant_tables;

-- Seeder Data Staf Awal (4 Role Lengkap)
INSERT INTO
    public.staff_profiles (name, pin_code, role)
VALUES (
        'Ramon (Owner)',
        '111111',
        'admin'
    ),
    (
        'Budi (Manager)',
        '222222',
        'manager'
    ),
    (
        'Sari (Kasir)',
        '123456',
        'cashier'
    ),
    (
        'Chef Agung',
        '654321',
        'kitchen'
    );

-- Seeder Kategori & Menu Awal
INSERT INTO
    public.categories (name, sort_order)
VALUES ('Makanan Utama', 1),
    ('Minuman', 2),
    ('Camilan & Dessert', 3);

INSERT INTO
    public.menus (
        category_id,
        name,
        price,
        kitchen_station
    )
VALUES (
        1,
        'Nasi Goreng Spesial FudOps',
        32000,
        'kitchen'
    ),
    (
        1,
        'Ayam Bakar Madu',
        35000,
        'kitchen'
    ),
    (
        1,
        'Mie Nyemek Pedas',
        28000,
        'kitchen'
    ),
    (
        2,
        'Es Kopi Susu Gula Aren',
        22000,
        'bar'
    ),
    (
        2,
        'Matcha Latte Ice',
        25000,
        'bar'
    ),
    (2, 'Lemon Tea', 15000, 'bar'),
    (
        3,
        'Croffle Caramel',
        24000,
        'pastry'
    );

-- Seeder Meja Awal
INSERT INTO
    public.restaurant_tables (table_number, area, capacity)
VALUES ('T-01', 'Indoor', 4),
    ('T-02', 'Indoor', 4),
    ('T-03', 'Indoor', 2),
    ('T-04', 'Outdoor', 4),
    ('T-05', 'Outdoor', 6);