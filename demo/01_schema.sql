-- Reference schema for the rule engine.
--   base.eav                  : the generic Entity-Attribute-Value store (inputs and outputs)
--   var.eav_aggregation_rules : rule definitions (logic stored as data)

CREATE SCHEMA IF NOT EXISTS base;
CREATE SCHEMA IF NOT EXISTS var;

CREATE TABLE IF NOT EXISTS base.eav (
    row_id            bigserial PRIMARY KEY,
    rand_id           text        NOT NULL DEFAULT gen_random_uuid()::text,
    entity_rand_id    text        NOT NULL,
    attribute_rand_id text        NOT NULL,
    member_rand_id    text        NOT NULL,
    value             jsonb       NOT NULL,          -- JSON array; value ->> 0 is the scalar
    start_time        timestamptz NOT NULL,
    end_time          timestamptz,                   -- NULL = still valid
    status            smallint    NOT NULL DEFAULT 1,
    fix               smallint    NOT NULL DEFAULT 0, -- 1 = manual override, wins when reading
    cr                timestamptz NOT NULL DEFAULT now(),
    cr_by_id          text,
    rev_seq           integer     NOT NULL DEFAULT 1,
    up                timestamptz NOT NULL DEFAULT now(),
    st_by_id          text
);

CREATE INDEX IF NOT EXISTS eav_attr_member_idx
    ON base.eav (attribute_rand_id, member_rand_id, status);

CREATE INDEX IF NOT EXISTS eav_target_idx
    ON base.eav (entity_rand_id, attribute_rand_id, status, member_rand_id);

CREATE TABLE IF NOT EXISTS var.eav_aggregation_rules (
    row_id                   bigserial PRIMARY KEY,
    title                    text      NOT NULL,
    operation_type           smallint  NOT NULL CHECK (operation_type IN (1, 2, 3, 4)),
    group_attribute_rand_id  text      NOT NULL,  -- attribute whose value is the group key
    filter_composition       text,                -- Filter DSL, NULL = all members
    formula                  text,                -- required for operation_type 2-4
    target_entity_rand_id    text      NOT NULL,
    target_attribute_rand_id text      NOT NULL,
    ord                      integer,             -- execution order
    status                   smallint  NOT NULL DEFAULT 1,
    cr                       timestamptz NOT NULL DEFAULT now(),
    up                       timestamptz
);
