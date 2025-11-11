Use projeto;

DROP TABLE IF EXISTS Avaliacao;
DROP TABLE IF EXISTS Pagamento;
DROP TABLE IF EXISTS Cliente_Viagem;
DROP TABLE IF EXISTS Viagem;
DROP TABLE IF EXISTS Cliente;
DROP TABLE IF EXISTS Fatura;
DROP TABLE IF EXISTS Funcionario;
DROP TABLE IF EXISTS Avaliacao_Log;

DROP PROCEDURE IF EXISTS sp_detalhes_viagem_cliente;

DROP FUNCTION IF EXISTS fn_destino_por_estacao;
DROP FUNCTION IF EXISTS fn_total_gasto_cliente;
DROP FUNCTION IF EXISTS fn_media_avaliacao_funcionario;


-- Criação das tabelas conforme PDF

CREATE TABLE Cliente (
    cli_id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    cli_nome VARCHAR(100),
    cli_telefone INT,
    cli_paymethod VARCHAR(50)
);

CREATE TABLE Fatura (
    fat_id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    fat_valor FLOAT,
    fat_nif BIGINT
);

CREATE TABLE Funcionario (
    fun_id INT AUTO_INCREMENT PRIMARY KEY,
    fun_nome VARCHAR(100),
    fun_transporte VARCHAR(100),
    fun_matricula VARCHAR(20)
);

CREATE TABLE Viagem (
    via_id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    via_fun_id INT,
    via_data VARCHAR(20),
    via_partida VARCHAR(50),
    via_chegada VARCHAR(50)
);

CREATE TABLE Cliente_Viagem (
	cv_id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    cv_cli_id INT,
    cv_via_id INT
);

CREATE TABLE Avaliacao (
    ava_id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    ava_cli_id INT,
    ava_fun_id INT,
    ava_nota INT,
    ava_coment VARCHAR(50)
);

CREATE TABLE Pagamento (
    pag_id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    pag_cli_id INT,
    pag_fun_id INT,
    pag_status VARCHAR(50),
    pag_valor DOUBLE,
    pag_fat_id INT
);


-- Definir Chaves Estrangeiras
ALTER TABLE Viagem ADD CONSTRAINT Viagem_fk_Funcionario
    FOREIGN KEY (via_fun_id) REFERENCES Funcionario(fun_id) ON DELETE SET NULL;

ALTER TABLE Cliente_Viagem ADD CONSTRAINT Cliente_Viagem_fk_Cliente
    FOREIGN KEY (cv_cli_id) REFERENCES Cliente(cli_id) ON DELETE SET NULL;

ALTER TABLE Cliente_Viagem ADD CONSTRAINT Cliente_Viagem_fk_Viagem
    FOREIGN KEY (cv_via_id) REFERENCES Viagem(via_id) ON DELETE CASCADE;

ALTER TABLE Avaliacao ADD CONSTRAINT Avaliacao_fk_Funcionario
    FOREIGN KEY (ava_fun_id) REFERENCES Funcionario(fun_id) ON DELETE CASCADE;

ALTER TABLE Pagamento ADD CONSTRAINT Pagamento_fk_Cliente
    FOREIGN KEY (pag_cli_id) REFERENCES Cliente(cli_id) ON DELETE CASCADE;
    
ALTER TABLE Pagamento ADD CONSTRAINT Pagamento_fk_Funcionario
    FOREIGN KEY (pag_fun_id) REFERENCES Funcionario(fun_id) ON DELETE CASCADE;
    
ALTER TABLE Pagamento ADD CONSTRAINT Pagamento_fk_Fatura
    FOREIGN KEY (pag_fat_id) REFERENCES Fatura(fat_id) ON DELETE CASCADE;



-- Procedimento que, dado o id do cliente, mostra uma tabela com os detalhes das suas viagens
DELIMITER //
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_detalhes_viagem_cliente`(IN p_cli_id INT)
BEGIN
    SELECT 
        cli_nome,
        via_data,
        via_partida,
        via_chegada,
        fun_nome,
        fun_transporte,
        pag_valor,
        pag_status
    FROM Cliente
    JOIN Cliente_Viagem ON cli_id = cv_cli_id
    JOIN Viagem ON via_id = cv_via_id
    JOIN Funcionario ON via_fun_id = fun_id
    LEFT JOIN Pagamento ON pag_cli_id = cli_id AND pag_fun_id = fun_id
    WHERE cli_id = p_cli_id;
END; //
DELIMITER ;


-- Função que, dada a estação do ano (conjunto de 3 meses), retorna o destino mais comum para essa estação
DELIMITER //
CREATE DEFINER=`root`@`localhost` FUNCTION `fn_destino_por_estacao`(mes_inicio INT, mes_fim INT) RETURNS varchar(255) CHARSET utf8mb4
    DETERMINISTIC
BEGIN
    DECLARE destinos VARCHAR(255);

    SELECT GROUP_CONCAT(via_chegada ORDER BY via_chegada SEPARATOR ', ') INTO destinos
    FROM (
        SELECT via_chegada, COUNT(*) AS total
        FROM Viagem
        WHERE (
            (mes_inicio <= mes_fim AND EXTRACT(MONTH FROM via_data) BETWEEN mes_inicio AND mes_fim)
            OR
            (mes_inicio > mes_fim AND (
                EXTRACT(MONTH FROM via_data) >= mes_inicio OR EXTRACT(MONTH FROM via_data) <= mes_fim
            ))
        )
        GROUP BY via_chegada
    ) AS contagens
    WHERE total = (
        SELECT MAX(total)
        FROM (
            SELECT COUNT(*) AS total
            FROM Viagem
            WHERE (
                (mes_inicio <= mes_fim AND EXTRACT(MONTH FROM via_data) BETWEEN mes_inicio AND mes_fim)
                OR
                (mes_inicio > mes_fim AND (
                    EXTRACT(MONTH FROM via_data) >= mes_inicio OR EXTRACT(MONTH FROM via_data) <= mes_fim
                ))
            )
            GROUP BY via_chegada
        ) AS sub
    );

    RETURN destinos;
END; //
DELIMITER ;


-- Função que retorna o total gasto por cliente
DELIMITER //
CREATE DEFINER=`root`@`localhost` FUNCTION `fn_total_gasto_cliente`(p_cli_id INT) RETURNS DECIMAL(10,2)
	DETERMINISTIC
BEGIN
  DECLARE total DECIMAL(10,2);
  SELECT SUM(pag_valor) INTO total
  FROM Pagamento
  WHERE pag_cli_id = p_cli_id AND pag_status = 'SUCEDIDO';
  RETURN IFNULL(total, 0);
END; //
DELIMITER ;



-- Trigger que garante que o ponto de partida é diferente do destino
DELIMITER //
CREATE TRIGGER tr_viagem_origem_igual_destino
BEFORE INSERT ON Viagem
FOR EACH ROW
BEGIN
  IF NEW.via_partida = NEW.via_chegada THEN
    SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'Erro: Partida e chegada não podem ser iguais.';
  END IF;
END; //
DELIMITER ;


-- Trigger que garante que a viagem tem sempre funcionário 
DELIMITER //
CREATE TRIGGER tr_viagem_sem_funcionario
BEFORE INSERT ON Viagem
FOR EACH ROW
BEGIN
  IF NEW.via_fun_id IS NULL THEN
    SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'Erro: Uma viagem deve ter um funcionário atribuído.';
  END IF;
END; //
DELIMITER ;

-- Trigger que impede Pagamentos com valores menores ou iguais a 0
DELIMITER //
CREATE TRIGGER tr_validar_valor_pagamento
BEFORE INSERT ON Pagamento
FOR EACH ROW
BEGIN
  IF NEW.pag_valor <= 0 THEN
    SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'Erro: Valor do pagamento deve ser positivo.';
  END IF;
END; //
DELIMITER ;


-- Tabela de logs de avaliações
CREATE TABLE Avaliacao_Log (
    log_id INT AUTO_INCREMENT PRIMARY KEY,
    ava_id INT,
    ava_cli_id INT,
    ava_fun_id INT,
    ava_nota INT,
    ava_coment VARCHAR(50),
    data_registro DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- Trigger que adiciona à log de avaliações sempre que uma é feita
DELIMITER //
CREATE TRIGGER tr_log_avaliacao
AFTER INSERT ON Avaliacao
FOR EACH ROW
BEGIN
    INSERT INTO Avaliacao_Log (ava_id, ava_cli_id, ava_fun_id, ava_nota, ava_coment)
    VALUES (NEW.ava_id, NEW.ava_cli_id, NEW.ava_fun_id, NEW.ava_nota, NEW.ava_coment);
END; //
DELIMITER ;