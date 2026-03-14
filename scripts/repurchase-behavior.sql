-- ============================================================
-- ANÁLISE: Comportamento de Recompra — Ciclo de Vida do Cliente
-- Autor: Milene Caldeira
-- ============================================================
-- Foco: entender com que frequência clientes voltam a comprar,
-- quanto tempo leva entre pedidos e como esse padrão varia
-- por segmento, plano e categoria de produto.
--
-- Window functions utilizadas:
--   LAG()         → captura a data do pedido anterior
--   ROW_NUMBER()  → sequencia os pedidos por cliente
--   LEAD()        → antecipa a data do próximo pedido
--   SUM() OVER()  → receita acumulada ao longo do tempo
--   AVG() OVER()  → médias móveis por grupo
-- ============================================================


-- ============================================================
-- BLOCO 1: SEQUENCIAMENTO DE PEDIDOS POR CLIENTE
-- Base para todas as análises de intervalo
-- ============================================================

-- Cada pedido com sua posição na jornada do cliente
-- e o intervalo em relação ao pedido anterior
WITH pedidos_sequenciados AS (
    SELECT
        id_pedido,
        id_cliente,
        nome_cliente,
        segmento,
        plano,
        data_pedido,
        produto,
        categoria,
        valor,
        ROW_NUMBER() OVER (
            PARTITION BY id_cliente
            ORDER BY data_pedido
        )                                                   AS numero_pedido,
        LAG(data_pedido) OVER (
            PARTITION BY id_cliente
            ORDER BY data_pedido
        )                                                   AS data_pedido_anterior,
        DATEDIFF(DAY,
            LAG(data_pedido) OVER (
                PARTITION BY id_cliente ORDER BY data_pedido
            ),
            data_pedido
        )                                                   AS dias_desde_ultimo_pedido,
        SUM(valor) OVER (
            PARTITION BY id_cliente
            ORDER BY data_pedido
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        )                                                   AS receita_acumulada
    FROM historico_pedidos
)
SELECT *
FROM pedidos_sequenciados
ORDER BY id_cliente, numero_pedido;


-- ============================================================
-- BLOCO 2: INTERVALO MÉDIO DE RECOMPRA POR CLIENTE
-- Quantos dias, em média, cada cliente leva para voltar?
-- ============================================================

WITH intervalos AS (
    SELECT
        id_cliente,
        nome_cliente,
        segmento,
        plano,
        DATEDIFF(DAY,
            LAG(data_pedido) OVER (PARTITION BY id_cliente ORDER BY data_pedido),
            data_pedido
        ) AS dias_entre_pedidos
    FROM historico_pedidos
)
SELECT
    id_cliente,
    nome_cliente,
    segmento,
    plano,
    COUNT(dias_entre_pedidos)               AS intervalos_medidos,
    ROUND(AVG(dias_entre_pedidos * 1.0), 0) AS intervalo_medio_dias,
    MIN(dias_entre_pedidos)                 AS menor_intervalo,
    MAX(dias_entre_pedidos)                 AS maior_intervalo,
    -- Desvio alto indica comportamento irregular de compra
    ROUND(STDEV(dias_entre_pedidos * 1.0), 0) AS desvio_padrao_dias
FROM intervalos
WHERE dias_entre_pedidos IS NOT NULL
GROUP BY id_cliente, nome_cliente, segmento, plano
ORDER BY intervalo_medio_dias;


-- ============================================================
-- BLOCO 3: INTERVALO MÉDIO POR SEGMENTO E PLANO
-- Clientes Premium compram com mais frequência que Standard?
-- ============================================================

WITH intervalos AS (
    SELECT
        id_cliente,
        segmento,
        plano,
        DATEDIFF(DAY,
            LAG(data_pedido) OVER (PARTITION BY id_cliente ORDER BY data_pedido),
            data_pedido
        ) AS dias_entre_pedidos
    FROM historico_pedidos
)
SELECT
    segmento,
    plano,
    COUNT(DISTINCT id_cliente)              AS clientes,
    COUNT(dias_entre_pedidos)               AS intervalos_medidos,
    ROUND(AVG(dias_entre_pedidos * 1.0), 0) AS intervalo_medio_dias,
    ROUND(MIN(dias_entre_pedidos * 1.0), 0) AS intervalo_minimo,
    ROUND(MAX(dias_entre_pedidos * 1.0), 0) AS intervalo_maximo
FROM intervalos
WHERE dias_entre_pedidos IS NOT NULL
GROUP BY segmento, plano
ORDER BY intervalo_medio_dias;


-- ============================================================
-- BLOCO 4: EVOLUÇÃO DO VALOR DO PEDIDO AO LONGO DO TEMPO
-- O cliente gasta mais conforme amadurece no relacionamento?
-- ============================================================

WITH pedidos_seq AS (
    SELECT
        id_cliente,
        nome_cliente,
        segmento,
        plano,
        data_pedido,
        valor,
        ROW_NUMBER() OVER (
            PARTITION BY id_cliente ORDER BY data_pedido
        ) AS numero_pedido,
        -- Média móvel dos últimos 3 pedidos para suavizar variações
        AVG(valor) OVER (
            PARTITION BY id_cliente
            ORDER BY data_pedido
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
        ) AS media_movel_3_pedidos
    FROM historico_pedidos
)
SELECT
    nome_cliente,
    segmento,
    plano,
    numero_pedido,
    data_pedido,
    valor,
    ROUND(media_movel_3_pedidos, 2)         AS media_movel_3_pedidos,
    -- Variação em relação ao pedido anterior
    ROUND(valor - LAG(valor) OVER (
        PARTITION BY id_cliente ORDER BY data_pedido
    ), 2)                                   AS variacao_valor_vs_anterior
FROM pedidos_seq
ORDER BY id_cliente, numero_pedido;


-- ============================================================
-- BLOCO 5: TICKET MÉDIO POR FASE DO RELACIONAMENTO
-- Early (1-3), Growth (4-8), Mature (9+)
-- ============================================================

WITH pedidos_seq AS (
    SELECT
        id_cliente,
        segmento,
        plano,
        valor,
        ROW_NUMBER() OVER (
            PARTITION BY id_cliente ORDER BY data_pedido
        ) AS numero_pedido
    FROM historico_pedidos
),
pedidos_com_fase AS (
    SELECT *,
        CASE
            WHEN numero_pedido BETWEEN 1 AND 3  THEN '1. Early (pedidos 1-3)'
            WHEN numero_pedido BETWEEN 4 AND 8  THEN '2. Growth (pedidos 4-8)'
            ELSE                                     '3. Mature (pedido 9+)'
        END AS fase_relacionamento
    FROM pedidos_seq
)
SELECT
    fase_relacionamento,
    segmento,
    COUNT(*)                        AS pedidos,
    ROUND(AVG(valor), 2)            AS ticket_medio,
    ROUND(SUM(valor), 2)            AS receita_total
FROM pedidos_com_fase
GROUP BY fase_relacionamento, segmento
ORDER BY fase_relacionamento, segmento;


-- ============================================================
-- BLOCO 6: PRÓXIMA COMPRA ESPERADA
-- Baseada no intervalo médio histórico de cada cliente
-- ============================================================

WITH intervalos AS (
    SELECT
        id_cliente,
        nome_cliente,
        segmento,
        plano,
        MAX(data_pedido)                    AS ultimo_pedido,
        COUNT(*)                            AS total_pedidos,
        AVG(DATEDIFF(DAY,
            LAG(data_pedido) OVER (PARTITION BY id_cliente ORDER BY data_pedido),
            data_pedido
        ))                                  AS intervalo_medio_dias
    FROM historico_pedidos
    GROUP BY id_cliente, nome_cliente, segmento, plano
)
SELECT
    nome_cliente,
    segmento,
    plano,
    total_pedidos,
    ultimo_pedido,
    ROUND(intervalo_medio_dias, 0)          AS ciclo_medio_dias,
    DATEADD(DAY,
        CAST(intervalo_medio_dias AS INT),
        ultimo_pedido
    )                                       AS proxima_compra_estimada,
    DATEDIFF(DAY, GETDATE(),
        DATEADD(DAY,
            CAST(intervalo_medio_dias AS INT),
            ultimo_pedido
        )
    )                                       AS dias_ate_proxima_compra
FROM intervalos
WHERE intervalo_medio_dias IS NOT NULL
ORDER BY dias_ate_proxima_compra;


-- ============================================================
-- BLOCO 7: RANKING DE CLIENTES POR FREQUÊNCIA E VALOR
-- Combina recência, frequência e valor — base de um modelo RFV
-- ============================================================

WITH metricas AS (
    SELECT
        id_cliente,
        nome_cliente,
        segmento,
        plano,
        MAX(data_pedido)                    AS ultimo_pedido,
        COUNT(*)                            AS frequencia,
        SUM(valor)                          AS valor_total,
        DATEDIFF(DAY, MAX(data_pedido), GETDATE()) AS recencia_dias
    FROM historico_pedidos
    GROUP BY id_cliente, nome_cliente, segmento, plano
)
SELECT
    nome_cliente,
    segmento,
    plano,
    recencia_dias,
    frequencia,
    ROUND(valor_total, 2)                   AS valor_total,
    -- Ranking independente por cada dimensão RFV
    RANK() OVER (ORDER BY recencia_dias ASC)        AS rank_recencia,
    RANK() OVER (ORDER BY frequencia DESC)          AS rank_frequencia,
    RANK() OVER (ORDER BY valor_total DESC)         AS rank_valor,
    -- Score composto RFV (menor recência + maior frequência + maior valor = melhor)
    RANK() OVER (ORDER BY recencia_dias ASC)
    + RANK() OVER (ORDER BY frequencia DESC)
    + RANK() OVER (ORDER BY valor_total DESC)       AS score_rfv
FROM metricas
ORDER BY score_rfv;
