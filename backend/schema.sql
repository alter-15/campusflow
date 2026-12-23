-- 从 app/database.py 的 SCHEMA 常量原样导出，仅用于建表参考

CREATE TABLE IF NOT EXISTS users (
    id TEXT PRIMARY KEY,
    username TEXT NOT NULL UNIQUE,
    display_name TEXT NOT NULL,
    role TEXT NOT NULL CHECK(role IN ('ADM','DISP','AI','OPS','ACC','RO')),
    password_hash TEXT NOT NULL,
    active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1)),
    capacity INTEGER NOT NULL DEFAULT 0 CHECK(capacity >= 0),
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS sessions (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id),
    token_hash TEXT NOT NULL UNIQUE,
    expires_at TEXT NOT NULL,
    revoked_at TEXT,
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS sites (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    x REAL NOT NULL CHECK(x >= 0 AND x <= 1000),
    y REAL NOT NULL CHECK(y >= 0 AND y <= 1000),
    capacity INTEGER NOT NULL CHECK(capacity > 0),
    current_quantity INTEGER NOT NULL CHECK(current_quantity >= 0 AND current_quantity <= capacity),
    target_quantity INTEGER NOT NULL CHECK(target_quantity >= 0 AND target_quantity <= capacity),
    safety_stock INTEGER NOT NULL CHECK(safety_stock >= 0 AND safety_stock <= target_quantity),
    low_threshold INTEGER NOT NULL CHECK(low_threshold >= safety_stock AND low_threshold <= target_quantity),
    high_threshold INTEGER NOT NULL CHECK(high_threshold >= target_quantity AND high_threshold <= capacity),
    site_type TEXT NOT NULL,
    status TEXT NOT NULL CHECK(status IN ('ENABLED','DISABLED','MAINTENANCE')),
    quality_status TEXT NOT NULL,
    last_valid_at TEXT NOT NULL,
    demand_bias REAL NOT NULL DEFAULT 0,
    version INTEGER NOT NULL DEFAULT 1,
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    UNIQUE(name, environment_kind)
);
CREATE TABLE IF NOT EXISTS routes (
    id TEXT PRIMARY KEY,
    source_site_id TEXT NOT NULL REFERENCES sites(id),
    target_site_id TEXT NOT NULL REFERENCES sites(id),
    distance_km REAL NOT NULL CHECK(distance_km > 0),
    travel_minutes INTEGER NOT NULL CHECK(travel_minutes > 0),
    cost_value REAL NOT NULL CHECK(cost_value >= 0),
    cost_unit TEXT NOT NULL,
    is_open INTEGER NOT NULL CHECK(is_open IN (0,1)),
    personnel_capacity INTEGER NOT NULL CHECK(personnel_capacity >= 0),
    vehicle_capacity INTEGER NOT NULL CHECK(vehicle_capacity >= 0),
    version INTEGER NOT NULL DEFAULT 1,
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    UNIQUE(source_site_id, target_site_id, environment_kind)
);
CREATE TABLE IF NOT EXISTS inventory_ledger (
    id TEXT PRIMARY KEY,
    site_id TEXT NOT NULL REFERENCES sites(id),
    entry_type TEXT NOT NULL,
    reference_id TEXT NOT NULL,
    before_quantity INTEGER NOT NULL CHECK(before_quantity >= 0),
    after_quantity INTEGER NOT NULL CHECK(after_quantity >= 0),
    delta INTEGER NOT NULL,
    reason_code TEXT NOT NULL,
    reason TEXT NOT NULL,
    actor_id TEXT REFERENCES users(id),
    occurred_at TEXT NOT NULL,
    source_run_id TEXT NOT NULL DEFAULT 'default',
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    UNIQUE(reference_id, site_id, entry_type)
);
CREATE TABLE IF NOT EXISTS observations (
    id TEXT PRIMARY KEY,
    site_id TEXT NOT NULL REFERENCES sites(id),
    input_kind TEXT NOT NULL,
    input_ref TEXT,
    processing_method TEXT NOT NULL CHECK(processing_method IN ('MODEL','MANUAL','SIMULATED','REPLAY')),
    count INTEGER CHECK(count >= 0),
    confidence REAL CHECK(confidence IS NULL OR (confidence >= 0 AND confidence <= 1)),
    quality_status TEXT NOT NULL,
    model_version TEXT,
    inference_ms INTEGER,
    observed_at TEXT NOT NULL,
    metadata_json TEXT NOT NULL,
    limitation TEXT NOT NULL,
    source_run_id TEXT NOT NULL DEFAULT 'default',
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    CHECK((quality_status = 'VALID' AND count IS NOT NULL) OR (quality_status <> 'VALID' AND count IS NULL)),
    CHECK((processing_method = 'MODEL' AND model_version IS NOT NULL AND inference_ms IS NOT NULL) OR (processing_method <> 'MODEL' AND model_version IS NULL AND inference_ms IS NULL))
);
CREATE TABLE IF NOT EXISTS ai_calibrations (
    id TEXT PRIMARY KEY,
    observation_id TEXT NOT NULL REFERENCES observations(id),
    original_count INTEGER NOT NULL CHECK(original_count >= 0),
    calibrated_count INTEGER NOT NULL CHECK(calibrated_count >= 0),
    reason_code TEXT NOT NULL,
    reason TEXT NOT NULL,
    actor_id TEXT NOT NULL REFERENCES users(id),
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS forecasts (
    id TEXT PRIMARY KEY,
    site_id TEXT NOT NULL REFERENCES sites(id),
    horizon_minutes INTEGER NOT NULL CHECK(horizon_minutes IN (5,15,30)),
    predicted_inflow INTEGER NOT NULL CHECK(predicted_inflow >= 0),
    predicted_outflow INTEGER NOT NULL CHECK(predicted_outflow >= 0),
    projected_quantity INTEGER NOT NULL CHECK(projected_quantity >= 0),
    generated_at TEXT NOT NULL,
    target_at TEXT NOT NULL,
    input_snapshot_json TEXT NOT NULL,
    baseline_version TEXT NOT NULL,
    quality TEXT NOT NULL,
    explanation TEXT NOT NULL,
    source_run_id TEXT NOT NULL DEFAULT 'default',
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS risk_events (
    id TEXT PRIMARY KEY,
    site_id TEXT NOT NULL REFERENCES sites(id),
    risk_type TEXT NOT NULL,
    status TEXT NOT NULL,
    occurrence_count INTEGER NOT NULL DEFAULT 1 CHECK(occurrence_count >= 1),
    suggestion_id TEXT,
    decision_snapshot_json TEXT NOT NULL,
    input_snapshot_json TEXT NOT NULL,
    occurred_at TEXT NOT NULL,
    source_run_id TEXT NOT NULL DEFAULT 'default',
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS suggestions (
    id TEXT PRIMARY KEY,
    risk_event_id TEXT NOT NULL REFERENCES risk_events(id),
    site_id TEXT NOT NULL REFERENCES sites(id),
    risk_type TEXT NOT NULL,
    source_site_id TEXT NOT NULL REFERENCES sites(id),
    target_site_id TEXT NOT NULL REFERENCES sites(id),
    route_id TEXT NOT NULL REFERENCES routes(id),
    quantity INTEGER NOT NULL CHECK(quantity >= 3),
    status TEXT NOT NULL CHECK(status IN ('PENDING_REVIEW','APPROVED','COMPLETED','CANCELLED','EXPIRED')),
    reason TEXT NOT NULL,
    input_snapshot_json TEXT NOT NULL,
    constraints_json TEXT NOT NULL,
    parameter_version TEXT NOT NULL,
    parameter_status TEXT NOT NULL CHECK(parameter_status = 'PROPOSED'),
    valid_until TEXT NOT NULL,
    version INTEGER NOT NULL DEFAULT 1,
    source_run_id TEXT NOT NULL DEFAULT 'default',
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS workorders (
    id TEXT PRIMARY KEY,
    suggestion_id TEXT UNIQUE REFERENCES suggestions(id),
    workorder_type TEXT NOT NULL CHECK(workorder_type IN ('BIKE_TRANSFER','BUS_CAPACITY_REVIEW','INVENTORY_CORRECTION','DEVICE_REVIEW')),
    source_site_id TEXT REFERENCES sites(id),
    target_site_id TEXT REFERENCES sites(id),
    route_id TEXT REFERENCES routes(id),
    suggested_quantity INTEGER NOT NULL CHECK(suggested_quantity >= 0),
    status TEXT NOT NULL CHECK(status IN ('PENDING_REVIEW','PENDING_ASSIGNMENT','PENDING_ACCEPTANCE','IN_PROGRESS','PENDING_VERIFICATION','COMPLETED','CANCELLED','REJECTED')),
    assigned_to TEXT REFERENCES users(id),
    executor_id TEXT REFERENCES users(id),
    cancel_reason TEXT,
    in_transit_disposition TEXT,
    source_run_id TEXT DEFAULT 'default',
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS workorder_history (
    id TEXT PRIMARY KEY,
    workorder_id TEXT NOT NULL REFERENCES workorders(id),
    from_status TEXT,
    to_status TEXT NOT NULL,
    action TEXT NOT NULL,
    actor_id TEXT REFERENCES users(id),
    reason TEXT NOT NULL,
    result TEXT NOT NULL,
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS submissions (
    id TEXT PRIMARY KEY,
    workorder_id TEXT NOT NULL REFERENCES workorders(id),
    version INTEGER NOT NULL CHECK(version >= 1),
    actual_quantity INTEGER NOT NULL CHECK(actual_quantity >= 0),
    note TEXT NOT NULL,
    evidence_json TEXT NOT NULL,
    submitted_by TEXT NOT NULL REFERENCES users(id),
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    UNIQUE(workorder_id, version)
);
CREATE TABLE IF NOT EXISTS submission_attachments (
    id TEXT PRIMARY KEY,
    submission_id TEXT NOT NULL REFERENCES submissions(id) ON DELETE CASCADE,
    expires_at TEXT NOT NULL,
    content BLOB
);
CREATE INDEX IF NOT EXISTS idx_submission_attachments_submission ON submission_attachments(submission_id);
CREATE INDEX IF NOT EXISTS idx_submission_attachments_expiry ON submission_attachments(expires_at) WHERE content IS NOT NULL;
CREATE TABLE IF NOT EXISTS acceptances (
    id TEXT PRIMARY KEY,
    acceptance_key TEXT NOT NULL UNIQUE,
    workorder_id TEXT NOT NULL REFERENCES workorders(id),
    submission_id TEXT NOT NULL REFERENCES submissions(id),
    decision TEXT NOT NULL CHECK(decision IN ('APPROVE','RETURN')),
    actual_quantity INTEGER NOT NULL CHECK(actual_quantity >= 0),
    note TEXT NOT NULL,
    evidence_json TEXT NOT NULL,
    accepted_by TEXT NOT NULL REFERENCES users(id),
    executor_id TEXT NOT NULL REFERENCES users(id),
    snapshot_json TEXT NOT NULL,
    source_run_id TEXT NOT NULL DEFAULT 'default',
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS audit_logs (
    id TEXT PRIMARY KEY,
    actor_id TEXT REFERENCES users(id),
    actor_role TEXT NOT NULL,
    action TEXT NOT NULL,
    object_type TEXT NOT NULL,
    object_id TEXT,
    previous_state TEXT,
    result TEXT NOT NULL,
    reason TEXT NOT NULL,
    details_json TEXT NOT NULL,
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS simulation_cases (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    description TEXT NOT NULL,
    events_json TEXT NOT NULL,
    expected_assertions_json TEXT NOT NULL,
    speed REAL NOT NULL CHECK(speed > 0),
    random_seed INTEGER NOT NULL,
    rules_version TEXT NOT NULL,
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS simulation_events (
    id TEXT PRIMARY KEY,
    case_id TEXT REFERENCES simulation_cases(id),
    event_type TEXT NOT NULL,
    site_id TEXT REFERENCES sites(id),
    route_id TEXT REFERENCES routes(id),
    payload_json TEXT NOT NULL,
    result_json TEXT NOT NULL,
    sequence_no INTEGER NOT NULL DEFAULT 1,
    source_run_id TEXT NOT NULL DEFAULT 'default',
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS bus_assessments (
    id TEXT PRIMARY KEY,
    risk_event_id TEXT NOT NULL UNIQUE REFERENCES risk_events(id),
    workorder_id TEXT NOT NULL UNIQUE REFERENCES workorders(id),
    site_id TEXT NOT NULL REFERENCES sites(id),
    input_snapshot_json TEXT NOT NULL,
    passenger_count INTEGER NOT NULL CHECK(passenger_count >= 0),
    vehicle_capacity INTEGER NOT NULL CHECK(vehicle_capacity > 0),
    trips INTEGER NOT NULL CHECK(trips > 0),
    pressure_ratio REAL NOT NULL CHECK(pressure_ratio >= 0),
    recommendation TEXT NOT NULL,
    parameter_status TEXT NOT NULL CHECK(parameter_status = 'PROPOSED'),
    source_run_id TEXT NOT NULL DEFAULT 'default',
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS workorder_revisions (
    id TEXT PRIMARY KEY,
    workorder_id TEXT NOT NULL REFERENCES workorders(id),
    revision INTEGER NOT NULL CHECK(revision >= 1),
    snapshot_json TEXT NOT NULL,
    actor_id TEXT NOT NULL REFERENCES users(id),
    reason TEXT NOT NULL,
    created_at TEXT NOT NULL,
    UNIQUE(workorder_id, revision)
);
CREATE TABLE IF NOT EXISTS inventory_corrections (
    id TEXT PRIMARY KEY,
    correction_key TEXT NOT NULL UNIQUE,
    workorder_id TEXT NOT NULL REFERENCES workorders(id),
    acceptance_id TEXT NOT NULL REFERENCES acceptances(id),
    site_id TEXT NOT NULL REFERENCES sites(id),
    ledger_id TEXT NOT NULL UNIQUE REFERENCES inventory_ledger(id),
    reason_code TEXT NOT NULL,
    reason TEXT NOT NULL,
    actor_id TEXT NOT NULL REFERENCES users(id),
    source_run_id TEXT NOT NULL DEFAULT 'default',
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS forecast_truth (
    id TEXT PRIMARY KEY,
    forecast_id TEXT NOT NULL UNIQUE REFERENCES forecasts(id),
    actual_inflow INTEGER NOT NULL CHECK(actual_inflow >= 0),
    actual_outflow INTEGER NOT NULL CHECK(actual_outflow >= 0),
    actual_quantity INTEGER NOT NULL CHECK(actual_quantity >= 0),
    baseline_quantity INTEGER NOT NULL CHECK(baseline_quantity >= 0),
    baseline_version TEXT NOT NULL,
    evidence_ref TEXT NOT NULL,
    actor_id TEXT NOT NULL REFERENCES users(id),
    source_run_id TEXT NOT NULL DEFAULT 'default',
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS replay_runs (
    id TEXT PRIMARY KEY,
    case_id TEXT NOT NULL REFERENCES simulation_cases(id),
    status TEXT NOT NULL CHECK(status IN ('RUNNING','COMPLETED','FAILED','CLEANED')),
    site_snapshot_json TEXT NOT NULL,
    route_snapshot_json TEXT NOT NULL,
    speed REAL NOT NULL CHECK(speed > 0),
    random_seed INTEGER NOT NULL,
    rules_version TEXT NOT NULL,
    source_label TEXT NOT NULL CHECK(source_label = 'REPLAY'),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    completed_at TEXT
);
CREATE TABLE IF NOT EXISTS cleanup_records (
    id TEXT PRIMARY KEY,
    replay_run_id TEXT NOT NULL UNIQUE REFERENCES replay_runs(id),
    plan_json TEXT NOT NULL,
    deleted_counts_json TEXT NOT NULL,
    retained_audit_count INTEGER NOT NULL CHECK(retained_audit_count >= 0),
    evidence_checksum TEXT NOT NULL,
    actor_id TEXT NOT NULL REFERENCES users(id),
    source_label TEXT NOT NULL CHECK(source_label = 'REPLAY'),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS auto_dispatch_runs (
    id TEXT PRIMARY KEY,
    request_key TEXT NOT NULL,
    requested_by TEXT NOT NULL REFERENCES users(id),
    source_site_id TEXT NOT NULL REFERENCES sites(id),
    target_site_id TEXT NOT NULL REFERENCES sites(id),
    planned_quantity INTEGER NOT NULL CHECK(planned_quantity > 0),
    reason TEXT NOT NULL,
    status TEXT NOT NULL CHECK(status IN ('QUEUED','ANALYZING','ADVICE_READY','WORKORDER_CREATED','ASSIGNED','EXECUTING','SUBMITTED','COMPLETED','FAILED')),
    source_label TEXT NOT NULL CHECK(source_label = 'SIMULATED'),
    workorder_id TEXT UNIQUE REFERENCES workorders(id),
    operator_id TEXT NOT NULL REFERENCES users(id),
    acceptor_id TEXT NOT NULL REFERENCES users(id),
    submission_id TEXT,
    advice_text TEXT,
    advice_model TEXT,
    advice_snapshot_at TEXT,
    error_code TEXT,
    error_message TEXT,
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    completed_at TEXT
);
CREATE TABLE IF NOT EXISTS auto_dispatch_events (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    run_id TEXT NOT NULL REFERENCES auto_dispatch_runs(id) ON DELETE CASCADE,
    status TEXT NOT NULL,
    message TEXT NOT NULL,
    created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS outbox (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    event_uuid TEXT NOT NULL UNIQUE,
    event_type TEXT NOT NULL,
    payload_json TEXT NOT NULL,
    source_run_id TEXT NOT NULL DEFAULT 'default',
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS settings (
    key TEXT PRIMARY KEY,
    value_json TEXT NOT NULL,
    unit TEXT NOT NULL,
    version TEXT NOT NULL,
    status TEXT NOT NULL CHECK(status IN ('PROPOSED','APPROVED','MEASURED')),
    scope TEXT NOT NULL,
    source_label TEXT NOT NULL CHECK(source_label IN ('REAL','SIMULATED','REPLAY')),
    environment_kind TEXT NOT NULL CHECK(environment_kind IN ('DEV','TEST','PROD')),
    correlation_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);
CREATE UNIQUE INDEX IF NOT EXISTS ux_auto_dispatch_request ON auto_dispatch_runs(requested_by, request_key);
CREATE INDEX IF NOT EXISTS ix_auto_dispatch_status ON auto_dispatch_runs(status, created_at);
CREATE UNIQUE INDEX IF NOT EXISTS ux_suggestions_active ON suggestions(site_id, risk_type, source_run_id) WHERE status IN ('PENDING_REVIEW','APPROVED');
CREATE UNIQUE INDEX IF NOT EXISTS ux_acceptance_approve ON acceptances(workorder_id, submission_id) WHERE decision = 'APPROVE';
CREATE INDEX IF NOT EXISTS ix_ledger_site ON inventory_ledger(site_id, created_at);
CREATE INDEX IF NOT EXISTS ix_ledger_history ON inventory_ledger(site_id, environment_kind, occurred_at);
CREATE INDEX IF NOT EXISTS ix_observations_site ON observations(site_id, created_at);
CREATE INDEX IF NOT EXISTS ix_risk_site ON risk_events(site_id, created_at);
CREATE INDEX IF NOT EXISTS ix_workorders_assigned ON workorders(assigned_to, status);
CREATE INDEX IF NOT EXISTS ix_outbox_created ON outbox(id, created_at);
CREATE INDEX IF NOT EXISTS ix_bus_assessments_run ON bus_assessments(source_run_id);
CREATE INDEX IF NOT EXISTS ix_revisions_workorder ON workorder_revisions(workorder_id, revision);
CREATE INDEX IF NOT EXISTS ix_corrections_workorder ON inventory_corrections(workorder_id, created_at);
CREATE INDEX IF NOT EXISTS ix_forecast_truth_created ON forecast_truth(created_at);
CREATE INDEX IF NOT EXISTS ix_forecast_site_environment_batch ON forecasts(site_id, environment_kind, generated_at);
CREATE INDEX IF NOT EXISTS ix_replay_runs_case ON replay_runs(case_id, created_at);
