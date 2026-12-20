# Correspondência entre a tese e o repositório

Tese: *Índice de Commodities Agrícolas Nacional - Brasil (ICAN-Br): proposta e métodos de análise
de complexidade* (Lucian Bogdan Bejan, UFRPE, 2027). Os apêndices citados são os da versão final
da tese.

## Por parte da tese

| Parte da tese | O que trata | Arquivo(s) no repositório |
|---|---|---|
| Cap. 5, seções 5.2 a 5.6 | Pesos brutos, pesos com piso e teto, quantidades, divisor, forma encadeada, revisões sem salto | `R/calcular_icanbr.R` (funções `calcular_pesos`, `pesos_em` e o laço de cálculo); trecho central no Apêndice F, seção F.1 |
| Cap. 5, seção 5.12 | Média móvel de três anos do VBP deflacionado pelo IPCA | `data/VBP_ICAN-Br_IPCA_2008_2025.csv`; `R/calcular_icanbr.R` |
| Apêndice A | Exemplo numérico com dados fictícios | (está só na tese) |
| Cap. 6, seção 6.8 e Apêndices B e C | Implementação em R, parâmetros e mensagens do script | `R/calcular_icanbr.R` (seção "PARAMETROS" = Apêndice B) |
| Cap. 7, seções 7.5 e 7.8 | GWPE: definição e parâmetros (d = 6, q de −10 a 10 em passos de 0,1) | `python/gwpe.py`; `R/gwpe_lote.R`, `R/gwpe_tabelas.R` (com `gwpe64.dll`) |
| Cap. 7, seções 7.6, 7.7 e 7.8 | DFA e MF-DFA: definição e parâmetros (59 escalas, de 4 a 939) | `python/mfdfa.py`; `R/mfdfa_lote.R` (com `mfdfa64.dll`); `R/dfa_pe_embaralhadas.R` |
| Cap. 7, seção 7.8 | Séries e arquivos de retornos (`*_logret_2011.dat`) | `python/exportar_retornos.py` |
| Cap. 8, seção 8.3 | Resultados da GWPE (Tabela 8; Figuras 5 a 7) | `python/gwpe.py`; `R/gwpe_lote.R`; `R/gwpe_tabelas.R` |
| Cap. 8, seção 8.4 | Resultados da DFA e da MF-DFA; séries embaralhadas (Tabela 9; Figuras 8 a 10) | `python/mfdfa.py` (`embaralhadas`); `R/mfdfa_lote.R`; `R/dfa_pe_embaralhadas.R` |
| Apêndice D | ICAN-Br US (BCB): conversão única pela taxa do BCB | `python/exportar_retornos.py` (calcula o ICAN-Br US (BCB) a partir dos preços em R$ e da taxa do BCB) |
| Apêndice E | Teste de sensibilidade: 10 contra 9 commodities (sem o suíno vivo) | `python/sensibilidade_10x9.py` |
| Apêndice F | Código central do índice e este repositório | `R/calcular_icanbr.R` |

## Por arquivo

| Arquivo | Linguagem | Entradas | Saídas | Depende de DLL |
|---|---|---|---|---|
| `R/calcular_icanbr.R` | R | `data/*_01_2011-2026.xlsx`, `data/Cambio_BCB.xlsx`, `data/VBP_ICAN-Br_IPCA_2008_2025.csv` | `data/ICAN-Br.xlsx` | não |
| `python/exportar_retornos.py` | Python | `data/ICAN-Br.xlsx` (abas `ICAN-Br`, `Precos_BRL`, `VBP_2008_2025_IPCA`), `data/Cambio_BCB.xlsx` | `resultados/retornos/*.dat` | não |
| `R/gwpe_lote.R` | R | `resultados/retornos/*.dat` | `resultados/gwpe/` (H e C por q) | `bin/gwpe64.dll` |
| `R/gwpe_tabelas.R` | R | `resultados/retornos/*.dat` | `resultados/gwpe_tabelas/` (q em passos de 1,0) | `bin/gwpe64.dll` |
| `R/mfdfa_lote.R` | R | `resultados/retornos/*.dat` | `resultados/mfdfa/` (tabelas e figuras) | `bin/mfdfa64.dll` |
| `R/dfa_pe_embaralhadas.R` | R | vetor de retornos | funções (DFA, entropia de permutação, embaralhadas) | não |
| `python/gwpe.py` | Python | vetor de retornos | `q`, `H`, `C` | não (equivale a `gwpe64.dll`) |
| `python/mfdfa.py` | Python | vetor de retornos | `h`, `tau`, `alpha`, `f` | não (equivale a `mfdfa64.dll`) |
| `python/sensibilidade_10x9.py` | Python | `data/ICAN-Br.xlsx` (abas `Precos_BRL`, `Precos_USD`, `VBP_2008_2025_IPCA`) | tabela impressa no terminal | não |

Os scripts em Python exigem `ABAS_AUXILIARES <- TRUE` em `R/calcular_icanbr.R`.
