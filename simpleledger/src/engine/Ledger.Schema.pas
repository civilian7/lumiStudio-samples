unit Ledger.Schema;

{ The SQLite schema. Each version is a list of statements; PRAGMA user_version says which a file has. A released version is
  never changed: what comes later is a new list. }

interface

const
  SchemaVersion = 11;

{ the statements that make version AVersion of the version before }
function SchemaStatements(AVersion: Integer): TArray<string>;

implementation

const
  Version1: array[0..27] of string = (
    '''
    CREATE TABLE taxpayer (
      id          INTEGER PRIMARY KEY CHECK (id = 1),
      full_name   TEXT NOT NULL DEFAULT '',
      birth_date  TEXT NOT NULL DEFAULT '',
      address     TEXT NOT NULL DEFAULT '',
      phone       TEXT NOT NULL DEFAULT '',
      mobile      TEXT NOT NULL DEFAULT '')
    ''',
    'INSERT INTO taxpayer (id) VALUES (1)',
    '''
    CREATE TABLE business (
      id             INTEGER PRIMARY KEY,
      trade_name     TEXT NOT NULL CHECK (trade_name <> ''),
      reg_no         TEXT NOT NULL DEFAULT '',
      address        TEXT NOT NULL DEFAULT '',
      opened_on      TEXT NOT NULL CHECK (opened_on = date(opened_on)),
      closed_on      TEXT CHECK (closed_on IS NULL OR closed_on = date(closed_on)),
      small_business INTEGER NOT NULL DEFAULT 1 CHECK (small_business IN (0, 1)),
      CHECK (closed_on IS NULL OR closed_on >= opened_on))
    ''',
    '''
    CREATE TABLE vat_period (
      business_id INTEGER NOT NULL REFERENCES business (id) ON DELETE CASCADE,
      valid_from  TEXT NOT NULL CHECK (valid_from = date(valid_from)),
      vat_type    INTEGER NOT NULL CHECK (vat_type BETWEEN 0 AND 2),
      PRIMARY KEY (business_id, valid_from)) WITHOUT ROWID
    ''',
    '''
    CREATE TABLE ledger (
      id            INTEGER PRIMARY KEY,
      business_id   INTEGER NOT NULL REFERENCES business (id) ON DELETE RESTRICT,
      income_type   INTEGER NOT NULL CHECK (income_type IN (30, 40)),
      industry      TEXT NOT NULL DEFAULT '',
      industry_code TEXT NOT NULL DEFAULT '',
      scale_group   INTEGER NOT NULL DEFAULT 0 CHECK (scale_group BETWEEN 0 AND 2),
      professional  INTEGER NOT NULL DEFAULT 0 CHECK (professional IN (0, 1)),
      UNIQUE (business_id, income_type))
    ''',
    '''
    CREATE TABLE account (
      code      TEXT PRIMARY KEY,
      kind      INTEGER NOT NULL CHECK (kind BETWEEN 0 AND 3),
      caption   TEXT NOT NULL,
      form_line INTEGER NOT NULL,
      position  INTEGER NOT NULL) WITHOUT ROWID
    ''',
    '''
    CREATE TABLE partner (
      id     INTEGER PRIMARY KEY,
      name   TEXT NOT NULL UNIQUE CHECK (name <> ''),
      reg_no TEXT NOT NULL DEFAULT '',
      phone  TEXT NOT NULL DEFAULT '')
    ''',
    'CREATE UNIQUE INDEX partner_reg_no ON partner (reg_no) WHERE reg_no <> ''''',
    '''
    CREATE TABLE asset (
      id                  INTEGER PRIMARY KEY,
      ledger_id           INTEGER NOT NULL REFERENCES ledger (id) ON DELETE RESTRICT,
      kind                INTEGER NOT NULL CHECK (kind BETWEEN 0 AND 6),
      name                TEXT NOT NULL CHECK (name <> ''),
      acquired_on         TEXT NOT NULL CHECK (acquired_on = date(acquired_on)),
      cost                INTEGER NOT NULL CHECK (cost > 0),
      method              INTEGER NOT NULL CHECK (method BETWEEN 0 AND 2),
      life_years          INTEGER NOT NULL CHECK (life_years = 0 OR life_years BETWEEN 2 AND 60),
      opening_year        INTEGER NOT NULL DEFAULT 0,
      opening_accumulated INTEGER NOT NULL DEFAULT 0 CHECK (opening_accumulated BETWEEN 0 AND cost),
      disposed_on         TEXT CHECK (disposed_on IS NULL OR disposed_on = date(disposed_on)),
      disposed_amount     INTEGER NOT NULL DEFAULT 0 CHECK (disposed_amount >= 0),
      CHECK (disposed_on IS NULL OR disposed_on >= acquired_on),
      CHECK ((method = 0) = (life_years = 0)),
      UNIQUE (ledger_id, name))
    ''',
    '''
    CREATE TABLE entry (
      id           INTEGER PRIMARY KEY,
      ledger_id    INTEGER NOT NULL REFERENCES ledger (id) ON DELETE RESTRICT,
      entry_date   TEXT NOT NULL CHECK (entry_date = date(entry_date)),
      kind         INTEGER NOT NULL CHECK (kind BETWEEN 0 AND 3),
      account_code TEXT NOT NULL REFERENCES account (code),
      description  TEXT NOT NULL CHECK (description <> ''),
      partner_id   INTEGER REFERENCES partner (id) ON DELETE RESTRICT,
      partner_name TEXT NOT NULL DEFAULT '',
      amount       INTEGER NOT NULL,
      vat          INTEGER NOT NULL DEFAULT 0,
      evidence     INTEGER NOT NULL CHECK (evidence BETWEEN 0 AND 5),
      payment      INTEGER NOT NULL CHECK (payment BETWEEN 0 AND 3),
      sales_count  INTEGER NOT NULL DEFAULT 0 CHECK (sales_count >= 0),
      memo         TEXT NOT NULL DEFAULT '',
      asset_id     INTEGER REFERENCES asset (id) ON DELETE RESTRICT,
      created_at   TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
      changed_at   TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
      CHECK (amount <> 0 OR kind = 3),
      CHECK (vat = 0 OR (vat > 0) = (amount > 0)),
      CHECK (asset_id IS NOT NULL OR (kind < 2 AND account_code <> 'depreciation')),
      CHECK (sales_count = 0 OR account_code = 'sales'))
    ''',
    'CREATE INDEX entry_by_day ON entry (ledger_id, entry_date, id)',
    'CREATE INDEX entry_by_account ON entry (ledger_id, account_code, entry_date)',
    'CREATE INDEX entry_by_asset ON entry (asset_id) WHERE asset_id IS NOT NULL',
    'CREATE INDEX entry_by_partner ON entry (partner_id) WHERE partner_id IS NOT NULL',
    '''
    CREATE TABLE depreciation (
      asset_id     INTEGER NOT NULL REFERENCES asset (id) ON DELETE RESTRICT,
      year         INTEGER NOT NULL,
      calculated   INTEGER NOT NULL CHECK (calculated >= 0),
      limit_amount INTEGER NOT NULL CHECK (limit_amount >= 0),
      amount       INTEGER NOT NULL CHECK (amount > 0 AND amount <= limit_amount),
      entry_id     INTEGER NOT NULL UNIQUE REFERENCES entry (id) ON DELETE RESTRICT,
      PRIMARY KEY (asset_id, year)) WITHOUT ROWID
    ''',
    '''
    CREATE TABLE inventory (
      ledger_id        INTEGER NOT NULL REFERENCES ledger (id) ON DELETE CASCADE,
      year             INTEGER NOT NULL,
      goods_opening    INTEGER CHECK (goods_opening >= 0),
      goods_closing    INTEGER CHECK (goods_closing >= 0),
      material_opening INTEGER CHECK (material_opening >= 0),
      material_closing INTEGER CHECK (material_closing >= 0),
      PRIMARY KEY (ledger_id, year)) WITHOUT ROWID
    ''',
    '''
    CREATE TABLE adjustment (
      id        INTEGER PRIMARY KEY,
      ledger_id INTEGER NOT NULL REFERENCES ledger (id) ON DELETE CASCADE,
      year      INTEGER NOT NULL,
      kind      INTEGER NOT NULL CHECK (kind BETWEEN 0 AND 5),
      reason    TEXT NOT NULL CHECK (reason <> ''),
      amount    INTEGER NOT NULL CHECK (amount > 0))
    ''',
    'CREATE INDEX adjustment_by_year ON adjustment (ledger_id, year, kind)',
    '''
    CREATE TABLE prior_revenue (
      ledger_id INTEGER NOT NULL REFERENCES ledger (id) ON DELETE CASCADE,
      year      INTEGER NOT NULL,
      amount    INTEGER NOT NULL CHECK (amount >= 0),
      PRIMARY KEY (ledger_id, year)) WITHOUT ROWID
    ''',
    '''
    CREATE TABLE closed_year (
      ledger_id INTEGER NOT NULL REFERENCES ledger (id) ON DELETE CASCADE,
      year      INTEGER NOT NULL,
      closed_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
      PRIMARY KEY (ledger_id, year)) WITHOUT ROWID
    ''',
    '''
    CREATE TRIGGER entry_insert_closed BEFORE INSERT ON entry
    WHEN EXISTS (SELECT 1 FROM closed_year c WHERE c.ledger_id = NEW.ledger_id
      AND c.year = CAST(substr(NEW.entry_date, 1, 4) AS INTEGER))
    BEGIN SELECT RAISE(ABORT, 'YEAR_CLOSED'); END
    ''',
    '''
    CREATE TRIGGER entry_update_closed BEFORE UPDATE ON entry
    WHEN EXISTS (SELECT 1 FROM closed_year c WHERE c.ledger_id IN (OLD.ledger_id, NEW.ledger_id)
      AND c.year IN (CAST(substr(OLD.entry_date, 1, 4) AS INTEGER), CAST(substr(NEW.entry_date, 1, 4) AS INTEGER)))
    BEGIN SELECT RAISE(ABORT, 'YEAR_CLOSED'); END
    ''',
    '''
    CREATE TRIGGER entry_delete_closed BEFORE DELETE ON entry
    WHEN EXISTS (SELECT 1 FROM closed_year c WHERE c.ledger_id = OLD.ledger_id
      AND c.year = CAST(substr(OLD.entry_date, 1, 4) AS INTEGER))
    BEGIN SELECT RAISE(ABORT, 'YEAR_CLOSED'); END
    ''',
    '''
    CREATE TRIGGER inventory_insert_closed BEFORE INSERT ON inventory
    WHEN EXISTS (SELECT 1 FROM closed_year c WHERE c.ledger_id = NEW.ledger_id AND c.year = NEW.year)
    BEGIN SELECT RAISE(ABORT, 'YEAR_CLOSED'); END
    ''',
    '''
    CREATE TRIGGER inventory_update_closed BEFORE UPDATE ON inventory
    WHEN EXISTS (SELECT 1 FROM closed_year c WHERE c.ledger_id = OLD.ledger_id AND c.year IN (OLD.year, NEW.year))
    BEGIN SELECT RAISE(ABORT, 'YEAR_CLOSED'); END
    ''',
    '''
    CREATE TRIGGER adjustment_insert_closed BEFORE INSERT ON adjustment
    WHEN EXISTS (SELECT 1 FROM closed_year c WHERE c.ledger_id = NEW.ledger_id AND c.year = NEW.year)
    BEGIN SELECT RAISE(ABORT, 'YEAR_CLOSED'); END
    ''',
    '''
    CREATE TRIGGER adjustment_delete_closed BEFORE DELETE ON adjustment
    WHEN EXISTS (SELECT 1 FROM closed_year c WHERE c.ledger_id = OLD.ledger_id AND c.year = OLD.year)
    BEGIN SELECT RAISE(ABORT, 'YEAR_CLOSED'); END
    ''',
    '''
    CREATE VIEW account_year AS
    SELECT ledger_id, CAST(substr(entry_date, 1, 4) AS INTEGER) AS year, account_code,
      SUM(amount) AS amount, SUM(vat) AS vat, COUNT(*) AS entries
    FROM entry GROUP BY ledger_id, year, account_code
    ''');

  { what came from a phone or a bank, and waits to be booked: docs/import-design.md }
  Version2: array[0..7] of string = (
    '''
    CREATE TABLE source (
      id        INTEGER PRIMARY KEY,
      ledger_id INTEGER NOT NULL REFERENCES ledger (id) ON DELETE CASCADE,
      kind      INTEGER NOT NULL CHECK (kind BETWEEN 0 AND 2),
      name      TEXT NOT NULL CHECK (name <> ''),
      issuer    TEXT NOT NULL DEFAULT '',
      tail      TEXT NOT NULL DEFAULT '',
      personal  INTEGER NOT NULL DEFAULT 0 CHECK (personal IN (0, 1)),
      UNIQUE (ledger_id, name))
    ''',
    '''
    CREATE TABLE received (
      id          INTEGER PRIMARY KEY,
      source_id   INTEGER NOT NULL REFERENCES source (id) ON DELETE RESTRICT,
      route       INTEGER NOT NULL CHECK (route BETWEEN 0 AND 2),
      used_on     TEXT NOT NULL CHECK (used_on = date(used_on)),
      used_at     TEXT NOT NULL DEFAULT '',
      direction   INTEGER NOT NULL CHECK (direction IN (0, 1)),
      cancelled   INTEGER NOT NULL DEFAULT 0 CHECK (cancelled IN (0, 1)),
      amount      INTEGER CHECK (amount > 0),
      foreign_sum TEXT NOT NULL DEFAULT '',
      balance     INTEGER,
      counterpart TEXT NOT NULL DEFAULT '',
      note        TEXT NOT NULL DEFAULT '',
      original    TEXT NOT NULL DEFAULT '',
      digest      TEXT NOT NULL,
      repeat_no   INTEGER NOT NULL DEFAULT 1 CHECK (repeat_no > 0),
      state       INTEGER NOT NULL DEFAULT 0 CHECK (state BETWEEN 0 AND 2),
      reason      INTEGER CHECK (reason BETWEEN 0 AND 8),
      received_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
      CHECK ((state = 2) = (reason IS NOT NULL)),
      UNIQUE (source_id, digest, repeat_no))
    ''',
    'CREATE INDEX received_by_state ON received (state, used_on)',
    '''
    CREATE TABLE received_entry (
      received_id INTEGER NOT NULL REFERENCES received (id) ON DELETE CASCADE,
      entry_id    INTEGER NOT NULL REFERENCES entry (id) ON DELETE CASCADE,
      created     INTEGER NOT NULL CHECK (created IN (0, 1)),
      PRIMARY KEY (received_id, entry_id)) WITHOUT ROWID
    ''',
    'CREATE INDEX received_entry_by_entry ON received_entry (entry_id)',
    '''
    CREATE TRIGGER received_entry_added AFTER INSERT ON received_entry
    BEGIN UPDATE received SET state = 1, reason = NULL WHERE id = NEW.received_id; END
    ''',
    '''
    CREATE TRIGGER received_entry_removed AFTER DELETE ON received_entry
    WHEN NOT EXISTS (SELECT 1 FROM received_entry r WHERE r.received_id = OLD.received_id)
    BEGIN UPDATE received SET state = 0 WHERE id = OLD.received_id AND state = 1; END
    ''',
    '''
    CREATE TABLE rule (
      id           INTEGER PRIMARY KEY,
      ledger_id    INTEGER NOT NULL REFERENCES ledger (id) ON DELETE CASCADE,
      source_kind  INTEGER NOT NULL DEFAULT 3 CHECK (source_kind BETWEEN 0 AND 3),
      direction    INTEGER NOT NULL CHECK (direction IN (0, 1)),
      pattern      TEXT NOT NULL CHECK (pattern <> ''),
      whole        INTEGER NOT NULL CHECK (whole IN (0, 1)),
      reason       INTEGER CHECK (reason BETWEEN 0 AND 8),
      kind         INTEGER CHECK (kind BETWEEN 0 AND 3),
      account_code TEXT NOT NULL DEFAULT '',
      partner_name TEXT NOT NULL DEFAULT '',
      evidence     INTEGER CHECK (evidence BETWEEN 0 AND 5),
      deductible   INTEGER CHECK (deductible IN (0, 1)),
      CHECK ((reason IS NULL) <> (kind IS NULL)),
      UNIQUE (ledger_id, source_kind, direction, pattern, whole))
    ''');

  { lists of card companies, columns placed by the user, and which items tell of the same }
  Version3: array[0..7] of string = (
    'ALTER TABLE received ADD COLUMN reg_no TEXT NOT NULL DEFAULT ''''',
    'ALTER TABLE received ADD COLUMN vat INTEGER CHECK (vat >= 0)',
    'ALTER TABLE received ADD COLUMN settles INTEGER REFERENCES entry (id) ON DELETE SET NULL',
    'ALTER TABLE received ADD COLUMN same_as INTEGER REFERENCES received (id) ON DELETE SET NULL',
    'CREATE INDEX received_by_settled ON received (settles) WHERE settles IS NOT NULL',
    'CREATE INDEX received_by_same ON received (same_as) WHERE same_as IS NOT NULL',
    '''
    CREATE TRIGGER settled_entry_deleted BEFORE DELETE ON entry
    BEGIN UPDATE received SET state = 0, reason = NULL, settles = NULL WHERE settles = OLD.id; END
    ''',
    '''
    CREATE TABLE layout (
      headings TEXT PRIMARY KEY CHECK (headings <> ''),
      of_card  INTEGER NOT NULL CHECK (of_card IN (0, 1)),
      columns  TEXT NOT NULL) WITHOUT ROWID
    ''');

  { public holidays declared for one day, and when a shop is closed }
  Version4: array[0..3] of string = (
    '''
    CREATE TABLE holiday (
      day     TEXT PRIMARY KEY CHECK (day = date(day)),
      caption TEXT NOT NULL CHECK (caption <> '')) WITHOUT ROWID
    ''',
    'ALTER TABLE business ADD COLUMN closed_on_holidays INTEGER NOT NULL DEFAULT 0 CHECK (closed_on_holidays IN (0, 1))',
    '''
    CREATE TABLE shop_week (
      business_id INTEGER NOT NULL REFERENCES business (id) ON DELETE CASCADE,
      weekday     INTEGER NOT NULL CHECK (weekday BETWEEN 1 AND 7),
      weeks       INTEGER NOT NULL CHECK (weeks BETWEEN 1 AND 3),
      PRIMARY KEY (business_id, weekday)) WITHOUT ROWID
    ''',
    '''
    CREATE TABLE shop_days (
      id          INTEGER PRIMARY KEY,
      business_id INTEGER NOT NULL REFERENCES business (id) ON DELETE CASCADE,
      first_day   TEXT NOT NULL CHECK (first_day = date(first_day)),
      last_day    TEXT NOT NULL CHECK (last_day = date(last_day)),
      is_open     INTEGER NOT NULL CHECK (is_open IN (0, 1)),
      caption     TEXT NOT NULL DEFAULT '',
      CHECK (last_day >= first_day))
    ''');

  { a name, a birthday, an address and telephones were kept only for the head of a form }
  Version5: array[0..0] of string = (
    'DROP TABLE taxpayer');

  { the National Tax Service's calendar; the partners' telephones were of no use to the book }
  Version6: array[0..2] of string = (
    'ALTER TABLE partner DROP COLUMN phone',
    'ALTER TABLE business ADD COLUMN withholding INTEGER NOT NULL DEFAULT 0 CHECK (withholding BETWEEN 0 AND 2)',
    '''
    CREATE TABLE tax_day (
      id      INTEGER PRIMARY KEY,
      day     TEXT NOT NULL CHECK (day = date(day)),
      caption TEXT NOT NULL CHECK (caption <> ''),
      period  TEXT NOT NULL DEFAULT '')
    ''');

  { what the comparison of the ways of filing asks for; fee -1: not known }
  Version7: array[0..0] of string = (
    '''
    CREATE TABLE tax_plan (
      year         INTEGER PRIMARY KEY,
      other_income INTEGER NOT NULL DEFAULT 0 CHECK (other_income >= 0),
      deductions   INTEGER NOT NULL DEFAULT 1500000 CHECK (deductions >= 0),
      loss_carried INTEGER NOT NULL DEFAULT 0 CHECK (loss_carried >= 0),
      fee          INTEGER NOT NULL DEFAULT -1 CHECK (fee >= -1))
    ''');

  { what comes back every month, and the files of the slips }
  Version8: array[0..4] of string = (
    '''
    CREATE TABLE recurring (
      id           INTEGER PRIMARY KEY,
      ledger_id    INTEGER NOT NULL REFERENCES ledger (id) ON DELETE CASCADE,
      day          INTEGER NOT NULL CHECK (day BETWEEN 1 AND 31),
      every_months INTEGER NOT NULL CHECK (every_months BETWEEN 1 AND 12),
      first_month  TEXT NOT NULL CHECK (first_month || '-01' = date(first_month || '-01')),
      last_month   TEXT NOT NULL DEFAULT '' CHECK (last_month = '' OR last_month >= first_month),
      account_code TEXT NOT NULL REFERENCES account (code),
      description  TEXT NOT NULL CHECK (description <> ''),
      partner_name TEXT NOT NULL DEFAULT '',
      amount       INTEGER NOT NULL CHECK (amount <> 0),
      vat          INTEGER NOT NULL DEFAULT 0,
      evidence     INTEGER NOT NULL CHECK (evidence BETWEEN 0 AND 5),
      payment      INTEGER NOT NULL CHECK (payment BETWEEN 0 AND 3),
      memo         TEXT NOT NULL DEFAULT '')
    ''',
    { without an entry the month was passed over; when the entry is deleted the month is open again }
    '''
    CREATE TABLE recurring_done (
      recurring_id INTEGER NOT NULL REFERENCES recurring (id) ON DELETE CASCADE,
      month        TEXT NOT NULL,
      entry_id     INTEGER UNIQUE REFERENCES entry (id) ON DELETE CASCADE,
      PRIMARY KEY (recurring_id, month)) WITHOUT ROWID
    ''',
    '''
    CREATE TABLE attachment (
      id       INTEGER PRIMARY KEY,
      entry_id INTEGER NOT NULL REFERENCES entry (id) ON DELETE CASCADE,
      name     TEXT NOT NULL CHECK (name <> ''),
      size     INTEGER NOT NULL CHECK (size > 0),
      added_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
      content  BLOB NOT NULL)
    ''',
    'CREATE INDEX attachment_by_entry ON attachment (entry_id)',
    { a slip may still be added to a closed year, but none is lost from it }
    '''
    CREATE TRIGGER attachment_delete_closed BEFORE DELETE ON attachment
    WHEN EXISTS (SELECT 1 FROM entry e JOIN closed_year c ON c.ledger_id = e.ledger_id
      AND c.year = CAST(substr(e.entry_date, 1, 4) AS INTEGER) WHERE e.id = OLD.entry_id)
    BEGIN SELECT RAISE(ABORT, 'YEAR_CLOSED'); END
    ''');

  { the user's own accounts, below those of the notice }
  Version9: array[0..6] of string = (
    '''
    CREATE TABLE sub_account (
      id           INTEGER PRIMARY KEY,
      account_code TEXT NOT NULL REFERENCES account (code),
      name         TEXT NOT NULL UNIQUE CHECK (name <> ''),
      hidden       INTEGER NOT NULL DEFAULT 0 CHECK (hidden IN (0, 1)))
    ''',
    'ALTER TABLE account ADD COLUMN hidden INTEGER NOT NULL DEFAULT 0 CHECK (hidden IN (0, 1))',
    'ALTER TABLE entry ADD COLUMN sub_id INTEGER REFERENCES sub_account (id)',
    'CREATE INDEX entry_by_sub ON entry (sub_id) WHERE sub_id IS NOT NULL',
    { without it they go on under its account }
    'ALTER TABLE recurring ADD COLUMN sub_id INTEGER REFERENCES sub_account (id) ON DELETE SET NULL',
    'ALTER TABLE rule ADD COLUMN sub_id INTEGER REFERENCES sub_account (id) ON DELETE SET NULL',
    { usual costs that have no line of their own in the statement }
    '''
    INSERT INTO sub_account (account_code, name)
    VALUES ('other_expense', '통신비'), ('other_expense', '전기·수도요금'), ('other_expense', '보험료'),
      ('other_expense', '교육비')
    ''');

  { the pictures of receipts before they are in the book. A picture is kept once: here while it waits, with the entry when it
    is booked }
  Version10: array[0..4] of string = (
    { those that came with a payment had their dashes, and were not seen to be the same as others }
    'UPDATE OR IGNORE partner SET reg_no = replace(reg_no, ''-'', '''') WHERE reg_no LIKE ''%-%''',
    '''
    CREATE TABLE receipt (
      id            INTEGER PRIMARY KEY,
      ledger_id     INTEGER NOT NULL REFERENCES ledger (id) ON DELETE CASCADE,
      name          TEXT NOT NULL CHECK (name <> ''),
      digest        TEXT NOT NULL,
      content       BLOB,
      attachment_id INTEGER UNIQUE REFERENCES attachment (id) ON DELETE CASCADE,
      created       INTEGER NOT NULL DEFAULT 0 CHECK (created IN (0, 1)),
      state         INTEGER NOT NULL DEFAULT 0 CHECK (state BETWEEN 0 AND 4),
      reading       TEXT NOT NULL DEFAULT '',
      model         TEXT NOT NULL DEFAULT '',
      approval_no   TEXT NOT NULL DEFAULT '',
      added_at      TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
      decided_at    TEXT NOT NULL DEFAULT '',
      CHECK ((content IS NULL) = (attachment_id IS NOT NULL)),
      CHECK ((state = 3) = (attachment_id IS NOT NULL)),
      UNIQUE (ledger_id, digest))
    ''',
    'CREATE INDEX receipt_by_state ON receipt (ledger_id, state)',
    { the picture waits again when its entry goes }
    '''
    CREATE TRIGGER receipt_entry_deleted BEFORE DELETE ON entry
    BEGIN
      UPDATE receipt
      SET content = (SELECT a.content FROM attachment a WHERE a.id = receipt.attachment_id),
        attachment_id = NULL, created = 0, decided_at = '', state = CASE WHEN reading = '' THEN 0 ELSE 1 END
      WHERE attachment_id IN (SELECT a.id FROM attachment a WHERE a.entry_id = OLD.id);
    END
    ''',
    '''
    CREATE TABLE reading_cost (
      month         TEXT NOT NULL,
      model         TEXT NOT NULL,
      input_tokens  INTEGER NOT NULL,
      output_tokens INTEGER NOT NULL,
      PRIMARY KEY (month, model)) WITHOUT ROWID
    ''');

  { the money ahead, and what was paid of the dealings on credit: docs/cash-plan-design.md }
  Version11: array[0..8] of string = (
    { without its row the plan is not used }
    '''
    CREATE TABLE cash_setting (
      id        INTEGER PRIMARY KEY CHECK (id = 1),
      starts_on TEXT NOT NULL CHECK (starts_on = date(starts_on)),
      keep      INTEGER NOT NULL DEFAULT 0 CHECK (keep >= 0))
    ''',
    { of an account; without one of the cash, or of the bank when no account is registered }
    '''
    CREATE TABLE cash_balance (
      id        INTEGER PRIMARY KEY,
      source_id INTEGER REFERENCES source (id) ON DELETE CASCADE,
      in_cash   INTEGER NOT NULL DEFAULT 0 CHECK (in_cash IN (0, 1)),
      day       TEXT NOT NULL CHECK (day = date(day)),
      amount    INTEGER NOT NULL,
      CHECK (in_cash = 0 OR source_id IS NULL))
    ''',
    { less than zero goes out; every_months 0 is once }
    '''
    CREATE TABLE cash_item (
      id           INTEGER PRIMARY KEY,
      day          TEXT NOT NULL CHECK (day = date(day)),
      every_months INTEGER NOT NULL DEFAULT 0 CHECK (every_months BETWEEN 0 AND 12),
      last_month   TEXT NOT NULL DEFAULT '',
      kind         INTEGER NOT NULL CHECK (kind BETWEEN 0 AND 8),
      caption      TEXT NOT NULL CHECK (caption <> ''),
      amount       INTEGER NOT NULL CHECK (amount <> 0))
    ''',
    { what the user made of one line of the plan: another day or amount, done, or left out }
    '''
    CREATE TABLE cash_change (
      origin   INTEGER NOT NULL CHECK (origin BETWEEN 0 AND 5),
      item_key TEXT NOT NULL,
      day      TEXT CHECK (day = date(day)),
      amount   INTEGER,
      state    INTEGER NOT NULL DEFAULT 0 CHECK (state BETWEEN 0 AND 2),
      PRIMARY KEY (origin, item_key)) WITHOUT ROWID
    ''',
    { no part of the entry: also for one of a closed year }
    '''
    CREATE TABLE credit_payment (
      id       INTEGER PRIMARY KEY,
      entry_id INTEGER NOT NULL REFERENCES entry (id) ON DELETE CASCADE,
      paid_on  TEXT NOT NULL CHECK (paid_on = date(paid_on)),
      amount   INTEGER NOT NULL CHECK (amount > 0))
    ''',
    'CREATE INDEX credit_payment_by_entry ON credit_payment (entry_id)',
    { without a choice those that are not personal }
    'ALTER TABLE source ADD COLUMN in_plan INTEGER CHECK (in_plan IN (0, 1))',
    { when a dealing on credit is paid: so many days after it, or on a day so many months later; both 0 not known }
    'ALTER TABLE partner ADD COLUMN pay_months INTEGER NOT NULL DEFAULT 0 CHECK (pay_months BETWEEN 0 AND 12)',
    'ALTER TABLE partner ADD COLUMN pay_day INTEGER NOT NULL DEFAULT 0 CHECK (pay_day BETWEEN 0 AND 180)');

function SchemaStatements(AVersion: Integer): TArray<string>;
begin
  Result := nil;
  case AVersion of
    1:
      for var Statement in Version1 do
        Result := Result + [Statement];
    2:
      for var Statement in Version2 do
        Result := Result + [Statement];
    3:
      for var Statement in Version3 do
        Result := Result + [Statement];
    4:
      for var Statement in Version4 do
        Result := Result + [Statement];
    5:
      for var Statement in Version5 do
        Result := Result + [Statement];
    6:
      for var Statement in Version6 do
        Result := Result + [Statement];
    7:
      for var Statement in Version7 do
        Result := Result + [Statement];
    8:
      for var Statement in Version8 do
        Result := Result + [Statement];
    9:
      for var Statement in Version9 do
        Result := Result + [Statement];
    10:
      for var Statement in Version10 do
        Result := Result + [Statement];
    11:
      for var Statement in Version11 do
        Result := Result + [Statement];
  end;
end;

end.
