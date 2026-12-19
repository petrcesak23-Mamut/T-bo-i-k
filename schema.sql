-- SKAUTSKÁ MAPA – PostgreSQL + PostGIS (centrální databáze)
CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Globální čítač změn pro synchronizaci
CREATE SEQUENCE change_seq;

CREATE TYPE user_role AS ENUM ('registered','manager','admin');
CREATE TYPE tri_value AS ENUM ('ANO','NE','NEZJISTENO','DLE_DOHODY');
CREATE TYPE approval_status AS ENUM ('pending','approved','rejected');
CREATE TYPE verification_status AS ENUM ('verified_operator','verified_user','unverified','pending_approval');

CREATE TABLE users (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  email text UNIQUE NOT NULL,
  password_hash text NOT NULL,
  display_name text NOT NULL,
  role user_role NOT NULL DEFAULT 'registered',
  created_at timestamptz NOT NULL DEFAULT now()
);

-- Rozšiřitelné kategorie a jejich parametry (admin může přidávat)
CREATE TABLE categories (
  id serial PRIMARY KEY,
  slug text UNIQUE NOT NULL,
  name text NOT NULL,
  color text NOT NULL,
  icon text NOT NULL,
  checklist_template jsonb NOT NULL DEFAULT '[]',
  change_seq bigint NOT NULL DEFAULT nextval('change_seq'),
  deleted_at timestamptz
);

CREATE TABLE category_fields (
  id serial PRIMARY KEY,
  category_id int NOT NULL REFERENCES categories(id),
  key text NOT NULL,
  label text NOT NULL,
  data_type text NOT NULL CHECK (data_type IN ('tri','int','number','text','enum')),
  enum_options jsonb,
  filterable boolean NOT NULL DEFAULT true,
  sort_order int NOT NULL DEFAULT 0,
  change_seq bigint NOT NULL DEFAULT nextval('change_seq'),
  UNIQUE (category_id, key)
);

CREATE TABLE facilities (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),   -- generuje i klient offline
  category_id int NOT NULL REFERENCES categories(id),
  name text NOT NULL,
  operator text,
  organization text,
  address text,
  location geography(Point,4326) NOT NULL,
  website text, booking_url text, facebook text,
  capacity_max int, capacity_children int, capacity_adults int,
  rooms int, beds int,
  -- dynamické parametry dle category_fields (hodnoty ANO/NE/NEZJISTENO/DLE_DOHODY, čísla…)
  params jsonb NOT NULL DEFAULT '{}',
  equipment jsonb NOT NULL DEFAULT '{}',
  surroundings jsonb NOT NULL DEFAULT '{}',
  status approval_status NOT NULL DEFAULT 'pending',
  verification verification_status NOT NULL DEFAULT 'pending_approval',
  source text,
  last_verified_at timestamptz,
  created_by uuid REFERENCES users(id),
  managed_by uuid REFERENCES users(id),
  is_demo boolean NOT NULL DEFAULT false,
  updated_at timestamptz NOT NULL DEFAULT now(),
  change_seq bigint,            -- přiděleno až při schválení / schválené změně
  deleted_at timestamptz        -- tombstone
);
CREATE INDEX facilities_geo ON facilities USING gist (location);
CREATE INDEX facilities_seq ON facilities (change_seq) WHERE status='approved';

-- Veřejné kontakty vs. interní poznámky (oddělené)
CREATE TABLE facility_contacts (
  facility_id uuid REFERENCES facilities(id),
  person text, phone text, email text,
  PRIMARY KEY (facility_id)
);
CREATE TABLE facility_internal_notes (
  facility_id uuid PRIMARY KEY REFERENCES facilities(id),
  note text, updated_by uuid REFERENCES users(id), updated_at timestamptz DEFAULT now()
);

-- Doprava (předpočítaná skutečná trasa; NULL = nezjištěno)
CREATE TABLE facility_transport (
  facility_id uuid PRIMARY KEY REFERENCES facilities(id),
  train_station text, train_km numeric, train_walk_min int,
  bus_stop text, bus_km numeric,
  nearest_town text, nearest_town_km numeric,
  car_access tri_value DEFAULT 'NEZJISTENO',
  bus_access tri_value DEFAULT 'NEZJISTENO',
  parking_capacity int,
  computed_at timestamptz
);

CREATE TABLE prices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  facility_id uuid NOT NULL REFERENCES facilities(id),
  kind text NOT NULL CHECK (kind IN ('child_night','adult_night','leader_night','whole_object',
     'campsite','tent','energy','wood','cleaning','other')),
  label text,
  amount_czk numeric(10,2) NOT NULL,
  valid_from date, valid_to date,
  updated_at timestamptz NOT NULL DEFAULT now(),
  change_seq bigint
);

CREATE TABLE photos (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  facility_id uuid NOT NULL REFERENCES facilities(id),
  kind text NOT NULL,            -- objekt, pokoj, kuchyně, sociálky, venku, tábořiště, okolí
  caption text, taken_on date,
  storage_key text NOT NULL, thumb_key text,
  status approval_status NOT NULL DEFAULT 'pending',
  uploaded_by uuid REFERENCES users(id),
  change_seq bigint, deleted_at timestamptz
);

CREATE TABLE ratings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  facility_id uuid NOT NULL REFERENCES facilities(id),
  user_id uuid NOT NULL REFERENCES users(id),
  cleanliness smallint, equipment smallint, sanitary smallint,
  accessibility smallint, communication smallint, value_for_money smallint,
  comment text,
  status approval_status NOT NULL DEFAULT 'approved',
  created_at timestamptz DEFAULT now(),
  change_seq bigint,
  UNIQUE (facility_id, user_id)
);

-- Návrhy úprav sdílených dat (žádné přímé konfliktní zápisy)
CREATE TABLE facility_revisions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  facility_id uuid NOT NULL REFERENCES facilities(id),
  proposed_by uuid NOT NULL REFERENCES users(id),
  base_change_seq bigint,        -- verze, ze které návrh vychází
  patch jsonb NOT NULL,
  status approval_status NOT NULL DEFAULT 'pending',
  reviewed_by uuid REFERENCES users(id), reviewed_at timestamptz,
  created_at timestamptz DEFAULT now()
);

CREATE TABLE favorites (
  user_id uuid REFERENCES users(id),
  facility_id uuid REFERENCES facilities(id),
  PRIMARY KEY (user_id, facility_id)
);

-- Soukromá data uživatele (sync mezi jeho zařízeními)
CREATE TABLE trips (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES users(id),
  facility_id uuid REFERENCES facilities(id),
  name text NOT NULL,
  date_from date, date_to date, nights int,
  children int, adults int,
  transport text, arrive_time time, depart_time time,
  leader text, phone text, notes text,
  fields_hlc jsonb NOT NULL DEFAULT '{}',   -- HLC časová razítka po polích
  user_change_seq bigint NOT NULL DEFAULT nextval('change_seq'),
  deleted_at timestamptz
);
CREATE TABLE trip_checklist_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id uuid NOT NULL REFERENCES trips(id),
  section text NOT NULL,
  text text NOT NULL,
  priority text NOT NULL DEFAULT 'normal' CHECK (priority IN ('normal','important','critical')),
  done boolean NOT NULL DEFAULT false,
  is_custom boolean NOT NULL DEFAULT false,
  hlc text NOT NULL,
  user_change_seq bigint NOT NULL DEFAULT nextval('change_seq'),
  deleted_at timestamptz
);

-- Idempotence odeslaných operací z outboxu
CREATE TABLE sync_operations (
  op_id uuid PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES users(id),
  applied_at timestamptz NOT NULL DEFAULT now()
);

-- Audit
CREATE TABLE audit_log (
  id bigserial PRIMARY KEY,
  user_id uuid, action text, entity text, entity_id text,
  diff jsonb, at timestamptz DEFAULT now()
);

-- Při schválení: UPDATE facilities SET status='approved', change_seq=nextval('change_seq') WHERE id=...
-- Pull: SELECT ... WHERE status='approved' AND change_seq > :since ORDER BY change_seq LIMIT 500
