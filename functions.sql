-- Adiciona utilizador
CREATE OR REPLACE FUNCTION tam.fn_register_user(
    p_nif VARCHAR(9),
    p_nome VARCHAR(100),
    p_email VARCHAR(100),
    p_password_hash VARCHAR(255)
)
RETURNS TEXT AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM tam.users WHERE email = p_email) THEN
        RETURN 'EMAIL_EXISTE';
    END IF;

    IF EXISTS (SELECT 1 FROM tam.users WHERE nif = p_nif) THEN
        RETURN 'NIF_EXISTE';
    END IF;

    INSERT INTO tam.users (nif, nome, email, password_hash)
    VALUES (p_nif, p_nome, p_email, p_password_hash);

    RETURN 'SUCESSO';
END;
$$ LANGUAGE plpgsql;


-- Valida o login e adiciona o log de acesso
CREATE OR REPLACE FUNCTION tam.fn_validacao_e_acesso_log(
    p_email VARCHAR(100),
    p_password_hash VARCHAR(255)
)
RETURNS TABLE(
    sucesso BOOLEAN,
    user_id INT,
    user_nome VARCHAR(100),
    mensagem TEXT
) AS $$
DECLARE
    v_user RECORD;
BEGIN
    SELECT u.id, u.nome, u.password_hash INTO v_user
    FROM tam.users u
    WHERE u.email = p_email;

    IF NOT FOUND THEN
        INSERT INTO tam.access_logs (id_user, status)
        VALUES (NULL, 'failed');

        sucesso := FALSE;
        mensagem := 'Credenciais invalidas';
        RETURN NEXT;
        RETURN;
    END IF;

    IF v_user.password_hash = p_password_hash THEN
        INSERT INTO tam.access_logs (id_user, status)
        VALUES (v_user.id, 'success');

        sucesso := TRUE;
        user_id := v_user.id;
        user_nome := v_user.nome;
        mensagem := 'Acesso autorizado com sucesso';
        RETURN NEXT;
        RETURN;
    END IF;

    INSERT INTO tam.access_logs (id_user, status)
    VALUES (v_user.id, 'failed');

    sucesso := FALSE;
    mensagem := 'Credenciais invalidas';
    RETURN NEXT;
END;
$$ LANGUAGE plpgsql;


-- Lista utilizadores
CREATE OR REPLACE FUNCTION tam.fn_get_users()
RETURNS TABLE (
    id INT,
    nome VARCHAR(100),
    email VARCHAR(100)
) AS $$
BEGIN
    RETURN QUERY
    SELECT u.id, u.nome, u.email
    FROM tam.users u
    ORDER BY u.id;
END;
$$ LANGUAGE plpgsql;


-- Pesquisa utilizador por id
CREATE OR REPLACE FUNCTION tam.fn_user_search_id(
    p_user_id INT
)
RETURNS TABLE (
    id INT,
    nome VARCHAR,
    email VARCHAR,
    nif VARCHAR
) AS $$
BEGIN
    RETURN QUERY
    SELECT u.id, u.nome, u.email, u.nif
    FROM tam.users u
    WHERE u.id = p_user_id;
END;
$$ LANGUAGE plpgsql;


-- Atualiza utilizador
CREATE OR REPLACE FUNCTION tam.fn_atualiza_user(
    p_id INT,
    p_nome VARCHAR,
    p_email VARCHAR,
    p_password_hash VARCHAR,
    p_nif VARCHAR
)
RETURNS BOOLEAN AS $$
BEGIN
    UPDATE tam.users
    SET nome = p_nome,
        email = p_email,
        password_hash = p_password_hash,
        nif = p_nif
    WHERE id = p_id;

    RETURN FOUND;
END;
$$ LANGUAGE plpgsql;


-- Remove utilizador
CREATE OR REPLACE FUNCTION tam.fn_remove_utilizador(
    p_user_id INT
)
RETURNS BOOLEAN AS $$
BEGIN
    DELETE FROM tam.users WHERE id = p_user_id;

    RETURN FOUND;
END;
$$ LANGUAGE plpgsql;


-- Lista todos os logs de acesso
CREATE OR REPLACE FUNCTION tam.fn_get_access_logs()
RETURNS TABLE (
    log_id INT,
    utilizador_nome VARCHAR(100),
    utilizador_email VARCHAR(100),
    login_time TIMESTAMPTZ,
    status VARCHAR(20)
) AS $$
BEGIN
    RETURN QUERY
    SELECT a.id, u.nome, u.email, a.login_time, a.status
    FROM tam.access_logs a
    LEFT JOIN tam.users u ON a.id_user = u.id
    ORDER BY a.login_time DESC;
END;
$$ LANGUAGE plpgsql;


-- Lista os logs de um utilizador
CREATE OR REPLACE FUNCTION tam.fn_logs_search_id(
    p_user_id INT
)
RETURNS TABLE (
    log_id INT,
    login_time TIMESTAMPTZ,
    status VARCHAR
) AS $$
BEGIN
    RETURN QUERY
    SELECT a.id, a.login_time, a.status
    FROM tam.access_logs a
    WHERE a.id_user = p_user_id
    ORDER BY a.login_time DESC;
END;
$$ LANGUAGE plpgsql;


-- Obtém o último utilizador com acesso autorizado
CREATE OR REPLACE FUNCTION tam.fn_obter_ultimo_utilizador_autorizado()
RETURNS TABLE(
    nome_utilizador VARCHAR(100),
    email_utilizador VARCHAR(100),
    data_hora_acesso TIMESTAMPTZ
) AS $$
BEGIN
    RETURN QUERY
    SELECT u.nome, u.email, a.login_time
    FROM tam.access_logs a
    JOIN tam.users u ON a.id_user = u.id
    WHERE a.status = 'success'
    ORDER BY a.login_time DESC
    LIMIT 1;
END;
$$ LANGUAGE plpgsql;


-- Remove versões antigas (devices e alarmes já não estão ligados)
DROP FUNCTION IF EXISTS tam.adiciona_device(VARCHAR, VARCHAR, INT);
DROP FUNCTION IF EXISTS tam.fn_update_device(INT, VARCHAR, VARCHAR, INT);
DROP FUNCTION IF EXISTS tam.fn_alarms_by_device(INT);
DROP FUNCTION IF EXISTS tam.fn_desativa_alarme(INT);
DROP FUNCTION IF EXISTS tam.fn_desativa_alarme();
DROP FUNCTION IF EXISTS tam.fn_resolve_alarm(INT);


-- Adiciona device
CREATE OR REPLACE FUNCTION tam.adiciona_device(
    p_name VARCHAR,
    p_model VARCHAR
)
RETURNS INT AS $$
DECLARE
    v_id INT;
BEGIN
    INSERT INTO tam.devices (name, model)
    VALUES (p_name, p_model)
    RETURNING id INTO v_id;

    RETURN v_id;
END;
$$ LANGUAGE plpgsql;


-- Lista devices
CREATE OR REPLACE FUNCTION tam.fn_list_devices()
RETURNS SETOF tam.devices AS $$
BEGIN
    RETURN QUERY
    SELECT * FROM tam.devices ORDER BY id;
END;
$$ LANGUAGE plpgsql;


-- Obtém device por id
CREATE OR REPLACE FUNCTION tam.fn_list_devices_id(
    p_id INT
)
RETURNS SETOF tam.devices AS $$
BEGIN
    RETURN QUERY
    SELECT * FROM tam.devices WHERE id = p_id;
END;
$$ LANGUAGE plpgsql;


-- Atualiza device
CREATE OR REPLACE FUNCTION tam.fn_update_device(
    p_id_device INT,
    p_name VARCHAR,
    p_modelo VARCHAR
)
RETURNS BOOLEAN AS $$
BEGIN
    UPDATE tam.devices
    SET name = p_name,
        model = p_modelo
    WHERE id = p_id_device;

    RETURN FOUND;
END;
$$ LANGUAGE plpgsql;


-- Remove device
CREATE OR REPLACE FUNCTION tam.fn_remove_device(
    p_id_device INT
)
RETURNS BOOLEAN AS $$
BEGIN
    DELETE FROM tam.devices WHERE id = p_id_device;

    RETURN FOUND;
END;
$$ LANGUAGE plpgsql;


-- Adiciona leitura de temperatura e dispara o alarme geral se passar o limite
CREATE OR REPLACE FUNCTION tam.fn_processo_leitura_temperatura(
    p_id_device INT,
    p_temperature NUMERIC
)
RETURNS BOOLEAN AS $$
DECLARE
    limite_maximo NUMERIC := 40.00;
BEGIN
    IF p_id_device IS NULL OR p_temperature IS NULL THEN
        RAISE EXCEPTION 'ID do dispositivo ou temperatura não podem ser nulos!';
    END IF;

    INSERT INTO tam.temp_readings (id_device, temperature_value)
    VALUES (p_id_device, p_temperature);

    IF p_temperature > limite_maximo THEN
        INSERT INTO tam.alarm_events (trigger_reason)
        VALUES ('HIGH_TEMPERATURE')
        ON CONFLICT DO NOTHING;

        RETURN FOUND;
    END IF;

    RETURN FALSE;
END;
$$ LANGUAGE plpgsql;


-- Lista as últimas leituras de temperatura
CREATE OR REPLACE FUNCTION tam.fn_list_temp_readings(
    p_limit INT DEFAULT 50
)
RETURNS SETOF tam.temp_readings AS $$
BEGIN
    RETURN QUERY
    SELECT * FROM tam.temp_readings
    ORDER BY recorded_at DESC
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql;


-- Obtém a última leitura de um device
CREATE OR REPLACE FUNCTION tam.fn_latest_temp_reading(
    p_id_device INT
)
RETURNS SETOF tam.temp_readings AS $$
BEGIN
    RETURN QUERY
    SELECT * FROM tam.temp_readings
    WHERE id_device = p_id_device
    ORDER BY recorded_at DESC
    LIMIT 1;
END;
$$ LANGUAGE plpgsql;


-- Lista o histórico de temperaturas de um device entre duas datas
CREATE OR REPLACE FUNCTION tam.fn_temp_readings_by_device(
    p_id_device INT,
    p_inicio TIMESTAMPTZ,
    p_fim TIMESTAMPTZ
)
RETURNS SETOF tam.temp_readings AS $$
BEGIN
    RETURN QUERY
    SELECT * FROM tam.temp_readings
    WHERE id_device = p_id_device
      AND recorded_at BETWEEN p_inicio AND p_fim
    ORDER BY recorded_at;
END;
$$ LANGUAGE plpgsql;


-- Lista alarmes (só os ativos se p_ativos = TRUE)
CREATE OR REPLACE FUNCTION tam.fn_list_alarms(
    p_ativos BOOLEAN
)
RETURNS SETOF tam.alarm_events AS $$
BEGIN
    RETURN QUERY
    SELECT * FROM tam.alarm_events
    WHERE NOT p_ativos OR resolved_at IS NULL
    ORDER BY id DESC;
END;
$$ LANGUAGE plpgsql;


-- Adiciona comando a um device
-- alarm_on liga o alarme geral e alarm_off fecha o alarme ativo
CREATE OR REPLACE FUNCTION tam.fn_add_command(
    p_id_device INT,
    p_command TEXT
)
RETURNS INT AS $$
DECLARE
    v_novo_id INT;
BEGIN
    INSERT INTO tam.commands (id_device, command_text)
    VALUES (p_id_device, p_command)
    RETURNING id INTO v_novo_id;

    IF p_command = 'alarm_on' THEN
        INSERT INTO tam.alarm_events (trigger_reason)
        VALUES ('MANUAL_ACTIVATION')
        ON CONFLICT DO NOTHING;
    ELSIF p_command = 'alarm_off' THEN
        UPDATE tam.alarm_events
        SET resolved_at = now()
        WHERE resolved_at IS NULL;
    END IF;

    RETURN v_novo_id;
END;
$$ LANGUAGE plpgsql;


-- Lista todos os comandos
CREATE OR REPLACE FUNCTION tam.fn_list_commands()
RETURNS SETOF tam.commands AS $$
BEGIN
    RETURN QUERY
    SELECT * FROM tam.commands ORDER BY id DESC;
END;
$$ LANGUAGE plpgsql;


-- Lista os comandos pendentes de um device
CREATE OR REPLACE FUNCTION tam.fn_pending_commands(
    p_id_device INT
)
RETURNS SETOF tam.commands AS $$
BEGIN
    RETURN QUERY
    SELECT * FROM tam.commands
    WHERE id_device = p_id_device
      AND executed = FALSE
    ORDER BY id;
END;
$$ LANGUAGE plpgsql;


-- Marca comando como executado
CREATE OR REPLACE FUNCTION tam.fn_mark_command_done(
    p_id INT
)
RETURNS BOOLEAN AS $$
BEGIN
    UPDATE tam.commands
    SET executed = TRUE,
        executed_at = now()
    WHERE id = p_id
      AND executed = FALSE;

    RETURN FOUND;
END;
$$ LANGUAGE plpgsql;
