# ICAN-Br: código e dados auxiliares

Código em R e em Python da tese **"Índice de Commodities Agrícolas Nacional - Brasil (ICAN-Br):
proposta e métodos de análise de complexidade"**, de Lucian Bogdan Bejan (Universidade Federal
Rural de Pernambuco, Departamento de Estatística e Informática; tese para promoção a Professor
Titular, 2027).

O ICAN-Br é um índice diário de preços físicos de dez commodities agrícolas brasileiras (base 100
em 03/01/2011), com pesos pela média móvel de três anos do Valor Bruto da Produção (VBP)
deflacionado pelo IPCA, piso de 1%, teto de 25% e revisão trimestral sem salto. A tese também
mede a complexidade dos retornos com a entropia de permutação ponderada generalizada (GWPE) e com
a análise de flutuação destendenciada multifractal (MF-DFA).

> **Citação.** Cite a tese e a versão deste repositório (veja `CITATION.cff` e o botão
> "Cite this repository" do GitHub). O DOI da versão citada na tese está no Apêndice F, seção F.2.

## Estrutura

```
icanbr/
├── README.md
├── LICENSE                         código: MIT
├── CITATION.cff
├── requirements.txt                dependências do Python
├── R/
│   ├── calcular_icanbr.R           índice completo: leitura, controle de qualidade, pesos, subíndices, saída
│   ├── gwpe_lote.R                 GWPE (H e C) em lote, q de -10 a 10 em passos de 0,1
│   ├── gwpe_tabelas.R              GWPE em tabelas, q de -10 a 10 em passos de 1,0
│   ├── mfdfa_lote.R                MF-DFA em lote
│   └── dfa_pe_embaralhadas.R       DFA, entropia de permutação e teste por séries embaralhadas
├── python/
│   ├── gwpe.py                     GWPE (equivalente a gwpe64.dll)
│   ├── mfdfa.py                    MF-DFA (equivalente a mfdfa64.dll)
│   ├── exportar_retornos.py        gera os retornos logarítmicos (.dat) a partir do ICAN-Br.xlsx
│   └── sensibilidade_10x9.py       teste de sensibilidade: ICAN-Br com 10 e com 9 commodities
├── data/
│   ├── README.md                   origem e restrições dos dados
│   └── VBP_ICAN-Br_IPCA_2008_2025.csv   VBP por commodity (R$ bi a preços de set/2026, pelo IPCA)
├── bin/                            (vazio) bibliotecas gwpe64.dll e mfdfa64.dll, se você as tiver
└── docs/
    └── correspondencia.md          tabela: onde a tese usa cada arquivo
```

## Como reproduzir

Execute tudo a partir da **raiz do repositório**.

1. **Dados.** Coloque em `data/` os dez arquivos de preços do Cepea/Esalq
   (`*_01_2011-2026.xlsx`) e o `Cambio_BCB.xlsx` (taxa de venda diária do BCB, R$/US$). Veja
   `data/README.md`: os arquivos do Cepea são de uso restrito e **não** estão neste repositório.
2. **Índice (R).** Em `R/calcular_icanbr.R`, ajuste, se preciso, os parâmetros da seção
   "PARAMETROS" (o quadro de parâmetros está no Apêndice B da tese). Para usar os scripts em Python
   (passos 3 e 4), defina `ABAS_AUXILIARES <- TRUE`, que grava no `ICAN-Br.xlsx` as abas de preços e
   de VBP. Pacotes: `install.packages(c("readxl", "writexl"))`.
   ```r
   source("R/calcular_icanbr.R", encoding = "UTF-8")
   ```
   Saída: `data/ICAN-Br.xlsx`.
3. **Retornos.** Gera os arquivos `.dat` (uma coluna) com os log-retornos desde 03/01/2011:
   ```bash
   pip install -r requirements.txt
   python python/exportar_retornos.py data/ICAN-Br.xlsx data/Cambio_BCB.xlsx
   ```
4. **Complexidade e sensibilidade (Python).** Não precisam das DLLs:
   ```bash
   python python/sensibilidade_10x9.py data/ICAN-Br.xlsx
   ```
   ```python
   import numpy as np, sys; sys.path.insert(0, "python")
   from gwpe import gwpe; from mfdfa import mfdfa_completo
   r = np.loadtxt("resultados/retornos/ICAN_R_logret_2011.dat")
   q, H, C = gwpe(r)               # entropia e complexidade em função de q
   h, tau, alpha, f = mfdfa_completo(r)   # expoentes de Hurst generalizados e espectro
   ```

## As bibliotecas gwpe64.dll e mfdfa64.dll

Os scripts em R `gwpe_lote.R`, `gwpe_tabelas.R` e `mfdfa_lote.R` chamam as bibliotecas
`gwpe64.dll` e `mfdfa64.dll`. **Elas não são do autor deste repositório e não são distribuídas
aqui.** Quem as possui (ou as obtiver dos seus autores) deve colocá-las em `bin/`. Sem elas,
use `python/gwpe.py` e `python/mfdfa.py`, que reproduzem as bibliotecas (conferência nas séries
do ICAN-Br, desde 03/01/2011):

| Série | Diferença máxima em H e C (GWPE) | Diferença máxima em h(q) (MF-DFA) |
|---|---|---|
| ICAN-Br R | 3,3 × 10⁻¹⁵ e 3,8 × 10⁻¹⁵ | 6,8 × 10⁻⁵ |
| ICAN-Br US | 3,0 × 10⁻¹⁵ e 3,6 × 10⁻¹⁵ | 2,0 × 10⁻⁵ |
| ICAN-Br US (BCB) | 4,1 × 10⁻¹⁵ e 3,8 × 10⁻¹⁵ | 2,8 × 10⁻⁵ |
| Taxa de câmbio do BCB | 6,2 × 10⁻¹⁵ e 3,6 × 10⁻¹⁵ | 1,0 × 10⁻⁵ |

## Estado dos scripts

- Os módulos em Python (`gwpe.py`, `mfdfa.py`, `exportar_retornos.py`, `sensibilidade_10x9.py`)
  foram executados e reproduzem os números da tese (índice final de 352,03 em R$ e 112,20 em US$;
  352,70 e 112,43 sem o suíno vivo).
- Os scripts em R foram ajustados apenas quanto aos caminhos (relativos à raiz do repositório) e
  a `file_pattern` em `mfdfa_lote.R`, que passou a aceitar `.dat` além de `.txt`; **a execução em R
  dessas versões deve ser conferida pelo usuário**. `gwpe_*.R` e `mfdfa_lote.R` leem os `.dat`
  de `resultados/retornos/`.

## Licença

Código sob licença MIT (`LICENSE`), exceto onde um arquivo indicar outra. Os dados de terceiros
(Cepea/Esalq, BCB, MAPA, IBGE/FGV) seguem as condições das respectivas fontes
(veja `data/README.md`).
