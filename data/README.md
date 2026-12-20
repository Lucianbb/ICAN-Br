# Dados

## Incluído neste repositório

- `VBP_ICAN-Br_IPCA_2008_2025.csv`: Valor Bruto da Produção anual por commodity, de 2008 a 2025, em
  R$ bilhões a preços de setembro de 2026, deflacionado pelo IPCA. Separador `;` e decimal `,`.
  Colunas: ano; Soja; Boi gordo; Milho; Açúcar; Frango; Café; Suínos; Algodão; Arroz; Trigo.
  Origem: VBP do Ministério da Agricultura e Pecuária (MAPA), publicado em reais de setembro de 2026
  pelo IGP-DI, com a deflação desfeita e refeita pelo IPCA (Seção 5.12 e Apêndice A da tese).

## Não incluído (obtenha na fonte)

| Arquivo esperado em `data/` | O que é | Fonte |
|---|---|---|
| `*_01_2011-2026.xlsx` (10 arquivos, um por commodity) | Indicadores diários de preços, 03/01/2011 a 30/09/2026 | Cepea/Esalq-USP (uso restrito) |
| `Cambio_BCB.xlsx` | Taxa de câmbio de venda diária, R$/US$ (colunas `Data` e `Câmbio BCB (R$/US$)`) | Banco Central do Brasil |

- Os preços do Cepea são de uso restrito do órgão: não os publique neste repositório. O
  `.gitignore` já exclui `data/*.xls` e `data/*.xlsx`.
- O ICAN-Br e as séries de retornos derivadas dos preços do Cepea só devem ser publicados se o
  Cepea autorizar. Por isso `resultados/` também está no `.gitignore`.
- Os nomes dos arquivos do Cepea devem conter a chave de cada commodity (soja, boi, milho, acucar,
  frango, cafe, suin, algodao, arroz, trigo), como no parâmetro `CHAVES` de `calcular_icanbr.R`.
