Use projeto;

-- 1. Obter Informações do Cliente

SELECT cli_id, cli_nome, cli_telefone, cli_paymethod,
       COUNT(DISTINCT cv_via_id) AS total_viagens,
       GROUP_CONCAT(DISTINCT via_chegada SEPARATOR ', ') AS destinos_visitados,
       GROUP_CONCAT(DISTINCT ava_coment SEPARATOR '; ') AS descricao_avaliacoes
FROM Cliente
LEFT JOIN Cliente_Viagem ON cli_id = cv_cli_id
LEFT JOIN Viagem ON via_id = cv_via_id
LEFT JOIN Avaliacao ON ava_cli_id = cli_id
GROUP BY cli_id;


-- 2. Obter Informações dos Funcionários

SELECT fun_id, fun_nome, fun_transporte,
       COUNT(DISTINCT via_id) AS total_viagens,
       GROUP_CONCAT(DISTINCT via_chegada SEPARATOR ', ') AS destinos_conduzidos,
       ROUND(AVG(ava_nota), 2) AS media_avaliacoes
FROM Funcionario
LEFT JOIN Viagem ON via_fun_id = fun_id
LEFT JOIN Avaliacao ON ava_fun_id = fun_id
GROUP BY fun_id;


-- 3. Destinos mais visitados

SELECT via_chegada AS destino, COUNT(*) AS num_visitas
FROM Viagem
JOIN Cliente_Viagem ON via_id = cv_via_id
GROUP BY destino
ORDER BY num_visitas DESC;


-- 4. Destinos com mais lucro

SELECT via_chegada AS destino, SUM(pag_valor) AS total_lucro
FROM Viagem
JOIN Cliente_Viagem ON via_id = cv_via_id
JOIN Pagamento ON pag_cli_id = cv_cli_id
GROUP BY destino
ORDER BY total_lucro DESC;


-- 5. Destinos mais bem avaliados

SELECT via_chegada AS destino, ROUND(AVG(ava_nota), 2) AS media_avaliacoes
FROM Viagem
JOIN Cliente_Viagem ON via_id = cv_via_id
JOIN Avaliacao ON ava_cli_id = cv_cli_id
GROUP BY destino
ORDER BY media_avaliacoes DESC;

-- 6. Transporte mais utilizado

SELECT fun_transporte, COUNT(*) AS total_usos
FROM Funcionario
JOIN Viagem ON via_fun_id = fun_id
GROUP BY fun_transporte
HAVING total_usos = (
	SELECT MAX(total_usos)
    FROM (
		SELECT COUNT(*) AS total_usos
		FROM Funcionario
		JOIN Viagem ON via_fun_id = fun_id
		GROUP BY fun_transporte
    ) AS sub
);


-- 7. Detalhes da viagem do cliente. 
-- Para verificar outro cliente, insere um novo id

CALL sp_detalhes_viagem_cliente(10000);
CALL sp_detalhes_viagem_cliente(10001);
CALL sp_detalhes_viagem_cliente(10002);


-- 8. Funcionarios mais bem avaliados --

SELECT 
  fun_id,
  fun_nome,
  ROUND(AVG(ava_nota), 2) AS media_nota,
  COUNT(ava_id) AS num_avaliacoes
FROM Funcionario
JOIN Avaliacao ON ava_fun_id = fun_id
GROUP BY fun_id, fun_nome
ORDER BY media_nota DESC;



-- 9. Metodo de Pagamento mais frequente -- 

SELECT cli_paymethod, COUNT(*) AS qtd_clientes
FROM Cliente
GROUP BY cli_paymethod
HAVING qtd_clientes = (
	SELECT MAX(qtd_clientes)
	FROM (
		SELECT COUNT(*) AS qtd_clientes
		FROM Cliente
		GROUP BY cli_paymethod
	) AS sub
);


-- 10. NIF de todos os clientes --

SELECT DISTINCT cli_id, cli_nome, fat_nif as NIF
FROM Cliente
JOIN Pagamento ON cli_id = pag_cli_id
JOIN Fatura ON pag_fat_id = fat_id;


-- 11. Total de viagens por mes -- 

SELECT SUBSTRING(via_data, 1, 7) AS mes, COUNT(*) AS total_viagens
FROM Viagem
GROUP BY mes
ORDER BY mes;


-- 12. Cliente mais fiel (com mais viagens)

SELECT cli_id, cli_nome, COUNT(cv_via_id) AS total_viagens
FROM Cliente
JOIN Cliente_Viagem ON cli_id = cv_cli_id
GROUP BY cli_id
HAVING total_viagens = (
SELECT MAX(total_viagens)
	FROM (
		SELECT COUNT(cv_via_id) AS total_viagens
		FROM Cliente
		JOIN Cliente_Viagem ON cli_id = cv_cli_id
		GROUP BY cli_id
	) AS sub
);

-- 13. Modelos de carro mais rentáveis

SELECT fun_transporte, sum(pag_valor) AS transporte_receita
FROM Funcionario, Pagamento
WHERE fun_id = pag_fun_id
GROUP BY fun_transporte
ORDER BY transporte_receita DESC;

-- 14. Total de receitas por funcionário

SELECT fun_id, fun_nome, sum(pag_valor) AS total_receita
FROM Funcionario, Pagamento
WHERE fun_id = pag_fun_id
GROUP BY fun_id
ORDER BY total_receita DESC;


-- 15. Clientes que mais gastaram

SELECT cli_id, cli_nome, fn_total_gasto_cliente(cli_id) AS total_gasto
FROM Cliente
ORDER BY total_gasto DESC;


-- 16. Destino mais comum para cada estação do ano

SELECT 'Inverno' AS estacao, fn_destino_por_estacao(12, 2) AS destino_mais_comum
-- UNION ALL - Junta as rows, sem remover duplicados
UNION ALL
SELECT 'Primavera', fn_destino_por_estacao(3, 5)
UNION ALL
SELECT 'Verao', fn_destino_por_estacao(6, 8)
UNION ALL
SELECT 'Outono', fn_destino_por_estacao(9, 11);


-- 17. Funcionários com média de avaliação acima da média geral de todos os funcionários

SELECT fun_id, fun_nome, AVG(ava_nota) AS media_avaliacao
FROM Funcionario, Avaliacao
WHERE ava_fun_id = fun_id
GROUP BY fun_id
HAVING media_avaliacao > (
	SELECT AVG(ava_nota)
	FROM Avaliacao
)
ORDER BY media_avaliacao DESC;


-- 18. Clientes que gastaram acima da média geral de todos os clientes

SELECT cli_id, cli_nome, fn_total_gasto_cliente(cli_id) AS total_pago
FROM Cliente
HAVING total_pago > (
  SELECT AVG(fn_total_gasto_cliente(cli_id))
  FROM Cliente
)
ORDER BY total_pago DESC;


-- TESTE DE TRIGGERs

-- Deve gerar: Erro: Partida e chegada não podem ser iguais.
INSERT INTO Viagem (via_fun_id, via_data, via_partida, via_chegada)
VALUES (1, '2025-06-15', 'Lisboa', 'Lisboa');

-- Deve gerar: Erro: Uma viagem deve ter um funcionário atribuído.
INSERT INTO Viagem (via_fun_id, via_data, via_partida, via_chegada)
VALUES (NULL, '2025-06-16', 'Lisboa', 'Coimbra');

-- Deve gerar: Erro: Valor do pagamento deve ser positivo.
INSERT INTO Pagamento (pag_cli_id, pag_fun_id, pag_status, pag_valor, pag_fat_id)
VALUES (1, 1, 'Pendente', -10.00, 1);

-- Inserir avaliação (isto irá acionar o trigger de log)
INSERT INTO Avaliacao (ava_cli_id, ava_fun_id, ava_nota, ava_coment)
VALUES (10009, 20007, 5, 'Excelente serviço! (ADICIONADO AS LOGS)');
SELECT * FROM Avaliacao_Log;