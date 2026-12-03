-- ============================================================
-- PROJETO: RETAIL ANALYTICS
-- ANALISE DE VENDAS, PRODUTOS, CLIENTES E DESEMPENHO COMERCIAL
-- Codigo ajustado para a estrutura real do banco retail_analytics
-- ============================================================

USE retail_analytics;

-- ============================================================
-- ETAPA 1 - CONFERENCIA DAS TABELAS E RELACIONAMENTOS
-- ============================================================

SHOW TABLES;

DESCRIBE lojas;
DESCRIBE clientes;
DESCRIBE produtos;
DESCRIBE vendas;

SELECT
    TABLE_NAME AS tabela,
    COLUMN_NAME AS coluna,
    REFERENCED_TABLE_NAME AS tabela_referenciada,
    REFERENCED_COLUMN_NAME AS coluna_referenciada
FROM INFORMATION_SCHEMA.KEY_COLUMN_USAGE
WHERE TABLE_SCHEMA = 'retail_analytics'
  AND REFERENCED_TABLE_NAME IS NOT NULL
ORDER BY TABLE_NAME, COLUMN_NAME;

-- CONSULTA DE CONEXAO ENTRE CLIENTES E VENDAS
SELECT
    c.id,
    c.nome AS cliente,
    v.id AS id_venda,
    v.data_venda,
    v.status
FROM clientes c
INNER JOIN vendas v ON c.id = v.cliente_id;

-- CONSULTA DE VENDAS, PRODUTOS E CLIENTES
-- Neste banco, cada registro da tabela vendas já possui um produto.
SELECT
    v.id AS id_venda,
    p.nome AS produto,
    c.nome AS cliente,
    v.quantidade,
    v.preco_unitario,
    v.desconto_percentual,
    ROUND(
        v.quantidade * v.preco_unitario *
        (1 - v.desconto_percentual / 100),
        2
    ) AS subtotal
FROM vendas v
INNER JOIN produtos p ON v.produto_id = p.id
INNER JOIN clientes c ON v.cliente_id = c.id;

-- ============================================================
-- QUESTAO 1 - DEFINICAO DOS CINCO INDICADORES (KPIs)
-- ============================================================

/*
KPI 1 - FATURAMENTO TOTAL:
Receita das vendas concluidas, considerando os descontos.

KPI 2 - QUANTIDADE DE VENDAS:
Total de registros de vendas concluidas.

KPI 3 - TICKET MEDIO:
Faturamento total dividido pela quantidade de vendas concluidas.

KPI 4 - PRODUTO MAIS VENDIDO:
Produto com maior quantidade de unidades vendidas.

KPI 5 - MARGEM DE LUCRO BRUTA:
Lucro bruto dividido pelo faturamento liquido, em percentual.
*/

-- ============================================================
-- QUESTAO 2 - CALCULO DOS CINCO KPIs
-- ============================================================

-- KPI 1: FATURAMENTO TOTAL
SELECT
    ROUND(
        COALESCE(SUM(
            v.quantidade * v.preco_unitario *
            (1 - v.desconto_percentual / 100)
        ), 0),
        2
    ) AS faturamento_total
FROM vendas v
WHERE v.status = 'Concluída';

-- KPI 2: QUANTIDADE DE VENDAS
SELECT
    COUNT(*) AS total_vendas
FROM vendas
WHERE status = 'Concluída';

-- KPI 3: TICKET MEDIO
SELECT
    ROUND(
        COALESCE(
            SUM(
                quantidade * preco_unitario *
                (1 - desconto_percentual / 100)
            ) / NULLIF(COUNT(*), 0),
            0
        ),
        2
    ) AS ticket_medio
FROM vendas
WHERE status = 'Concluída';

-- KPI 4: PRODUTO MAIS VENDIDO
SELECT
    p.nome AS produto,
    SUM(v.quantidade) AS unidades_vendidas
FROM produtos p
INNER JOIN vendas v ON p.id = v.produto_id
WHERE v.status = 'Concluída'
GROUP BY p.id, p.nome
ORDER BY unidades_vendidas DESC, p.nome ASC
LIMIT 1;

-- KPI 5: MARGEM DE LUCRO BRUTA
SELECT
    ROUND(
        COALESCE(
            (
                SUM(
                    v.quantidade *
                    (
                        v.preco_unitario *
                        (1 - v.desconto_percentual / 100)
                        - p.custo_unitario
                    )
                ) /
                NULLIF(
                    SUM(
                        v.quantidade * v.preco_unitario *
                        (1 - v.desconto_percentual / 100)
                    ),
                    0
                )
            ) * 100,
            0
        ),
        2
    ) AS margem_lucro_percentual
FROM vendas v
INNER JOIN produtos p ON v.produto_id = p.id
WHERE v.status = 'Concluída';

-- ============================================================
-- QUESTAO 3 - VIEW COM OS CINCO INDICADORES DO DASHBOARD
-- ============================================================

DROP VIEW IF EXISTS vw_dashboard_kpis;

CREATE VIEW vw_dashboard_kpis AS

-- KPI 1: FATURAMENTO TOTAL
SELECT
    'Faturamento Total' AS indicador,
    CAST(
        COALESCE(SUM(
            v.quantidade * v.preco_unitario *
            (1 - v.desconto_percentual / 100)
        ), 0) AS DECIMAL(15,2)
    ) AS valor,
    'R$' AS unidade,
    'Receita das vendas concluidas, com descontos' AS descricao
FROM vendas v
WHERE v.status = 'Concluída'

UNION ALL

-- KPI 2: QUANTIDADE DE VENDAS
SELECT
    'Quantidade de Vendas' AS indicador,
    CAST(COUNT(*) AS DECIMAL(15,2)) AS valor,
    'Vendas' AS unidade,
    'Total de vendas concluidas' AS descricao
FROM vendas
WHERE status = 'Concluída'

UNION ALL

-- KPI 3: TICKET MEDIO
SELECT
    'Ticket Medio' AS indicador,
    CAST(
        COALESCE(
            SUM(
                quantidade * preco_unitario *
                (1 - desconto_percentual / 100)
            ) / NULLIF(COUNT(*), 0),
            0
        ) AS DECIMAL(15,2)
    ) AS valor,
    'R$' AS unidade,
    'Valor medio por venda concluida' AS descricao
FROM vendas
WHERE status = 'Concluída'

UNION ALL

-- KPI 4: PRODUTO MAIS VENDIDO
SELECT
    'Produto Mais Vendido' AS indicador,
    CAST(
        COALESCE((
            SELECT SUM(v2.quantidade)
            FROM vendas v2
            WHERE v2.status = 'Concluída'
            GROUP BY v2.produto_id
            ORDER BY SUM(v2.quantidade) DESC, v2.produto_id ASC
            LIMIT 1
        ), 0) AS DECIMAL(15,2)
    ) AS valor,
    'Unidades' AS unidade,
    COALESCE((
        SELECT p2.nome
        FROM produtos p2
        INNER JOIN vendas v2 ON p2.id = v2.produto_id
        WHERE v2.status = 'Concluída'
        GROUP BY p2.id, p2.nome
        ORDER BY SUM(v2.quantidade) DESC, p2.id ASC
        LIMIT 1
    ), 'Sem vendas') AS descricao
FROM DUAL

UNION ALL

-- KPI 5: MARGEM DE LUCRO BRUTA
SELECT
    'Margem de Lucro Bruta' AS indicador,
    CAST(
        COALESCE(
            (
                SUM(
                    v.quantidade *
                    (
                        v.preco_unitario *
                        (1 - v.desconto_percentual / 100)
                        - p.custo_unitario
                    )
                ) /
                NULLIF(
                    SUM(
                        v.quantidade * v.preco_unitario *
                        (1 - v.desconto_percentual / 100)
                    ),
                    0
                )
            ) * 100,
            0
        ) AS DECIMAL(15,2)
    ) AS valor,
    '%' AS unidade,
    'Margem bruta das vendas concluidas' AS descricao
FROM vendas v
INNER JOIN produtos p ON v.produto_id = p.id
WHERE v.status = 'Concluída';

-- CONSULTA DOS CINCO KPIs
SELECT
    indicador,
    ROUND(valor, 2) AS valor,
    unidade,
    descricao
FROM vw_dashboard_kpis
ORDER BY CASE indicador
    WHEN 'Faturamento Total' THEN 1
    WHEN 'Quantidade de Vendas' THEN 2
    WHEN 'Ticket Medio' THEN 3
    WHEN 'Produto Mais Vendido' THEN 4
    WHEN 'Margem de Lucro Bruta' THEN 5
    ELSE 6
END;

-- ============================================================
-- CONSULTAS COMPLEMENTARES PARA OS GRAFICOS
-- ============================================================

-- GRAFICO 1: FATURAMENTO POR MES
SELECT
    DATE_FORMAT(data_venda, '%Y-%m') AS mes,
    ROUND(
        SUM(
            quantidade * preco_unitario *
            (1 - desconto_percentual / 100)
        ),
        2
    ) AS faturamento
FROM vendas
WHERE status = 'Concluída'
GROUP BY DATE_FORMAT(data_venda, '%Y-%m')
ORDER BY mes;

-- GRAFICO 2: FATURAMENTO POR CATEGORIA
SELECT
    p.categoria,
    ROUND(
        SUM(
            v.quantidade * v.preco_unitario *
            (1 - v.desconto_percentual / 100)
        ),
        2
    ) AS faturamento
FROM produtos p
INNER JOIN vendas v ON p.id = v.produto_id
WHERE v.status = 'Concluída'
GROUP BY p.categoria
ORDER BY faturamento DESC;

-- GRAFICO 3: RANKING DOS PRODUTOS
SELECT
    p.nome AS produto,
    SUM(v.quantidade) AS unidades_vendidas,
    ROUND(
        SUM(
            v.quantidade * v.preco_unitario *
            (1 - v.desconto_percentual / 100)
        ),
        2
    ) AS faturamento
FROM produtos p
INNER JOIN vendas v ON p.id = v.produto_id
WHERE v.status = 'Concluída'
GROUP BY p.id, p.nome
ORDER BY unidades_vendidas DESC, p.nome ASC;

-- GRAFICO 4: FATURAMENTO POR LOJA
-- A tabela vendas nao possui forma_pagamento; por isso, usamos loja.
SELECT
    l.nome AS loja,
    COUNT(DISTINCT v.id) AS total_vendas,
    ROUND(
        SUM(
            v.quantidade * v.preco_unitario *
            (1 - v.desconto_percentual / 100)
        ),
        2
    ) AS faturamento
FROM lojas l
INNER JOIN vendas v ON l.id = v.loja_id
WHERE v.status = 'Concluída'
GROUP BY l.id, l.nome
ORDER BY faturamento DESC;

-- GRAFICO 5: DESEMPENHO DOS CLIENTES
SELECT
    c.nome AS cliente,
    COUNT(DISTINCT v.id) AS total_compras,
    ROUND(
        SUM(
            v.quantidade * v.preco_unitario *
            (1 - v.desconto_percentual / 100)
        ),
        2
    ) AS valor_gasto
FROM clientes c
INNER JOIN vendas v ON c.id = v.cliente_id
WHERE v.status = 'Concluída'
GROUP BY c.id, c.nome
ORDER BY valor_gasto DESC, c.nome ASC
LIMIT 5;

-- ============================================================
-- FINALIZACAO E CONFERENCIA DO PROJETO
-- ============================================================

SHOW FULL TABLES
WHERE Table_type = 'VIEW';

SELECT * FROM vw_dashboard_kpis;

DESCRIBE vw_dashboard_kpis;

SHOW TABLES;

-- FIM DO PROJETO RETAIL ANALYTICS
