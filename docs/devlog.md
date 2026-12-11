# Devlog — Roque Linux

Uma entrada por versão pública. Datas dos marcos de desenvolvimento
são as dos commits do repositório de origem (histórico não publicado).

## 0.1 — 2026-12-10 (primeira publicação)

Primeira versão pública como ponto de partida reutilizável.
Estado herdado do desenvolvimento interno (out–dez/2026), já
validado no hardware de referência (RK3229, unidade MXQ).

Mudanças desta publicação:

- Repositório limpo e mínimo: fontes, configs, patches e scripts;
  binários gerados fora do git (kernel/módulos/DTB via build,
  imagem via Release).
- Rede automática por padrão: Ethernet DHCP; Wi-Fi e SSH opcionais
  via `.env` (sem segredos versionados).
- Imagem minimizada: p1 BOOT 64 MiB + p2 LOG 16 MiB (conteúdo real
  medido ~24 MB na p1), publicada como asset de Release em `.xz`.
- Wi-Fi embutido SSV6x5x vira extra opt-in (`extras/wifi-ssv6x5x/`):
  driver GPL obtido da fonte original em commit pinado; firmware
  proprietário baixado pelo usuário, nunca redistribuído aqui.

Testes realizados (hardware de referência, sessões de 2026):

- Soak formal: 10/10 boots frios com dmesg limpo (10/12).
- Warm reboot via SSH: 10/10 com reset global do CRU (prio 200)
  sobre TPL nativo; caminho `SYSTEM_RESET` via SMC e reset por
  watchdog falharam antes do fix (capturas seriais de sessão).
- Cold boot com TPL nativo/drv `sdram_rk322x`: repetido sem erro
  (10/12); conjunto final (imagem minimizada) aguarda a validação
  de release do mantenedor antes do upload.
- Carga 4 núcleos 45 s: máx. 78 °C @ 1,2 GHz, sem throttle severo
  (09/12). HDMI 1080p, áudio (3 cartões), IR, USB e pendrive lidos
  em sessões de 09/12.

Observações:

- Escopo: RK3229 (MXQ) apenas. Outras placas RK322x só entram
  quando testadas (ver `docs/hardware/`).
- Flash interna varia por unidade (NAND/eMMC); boot suportado é SD.
- Boot limpo final da linhagem anterior: zero linhas
  `error|failed|panic` no dmesg (10/12).

## Desenvolvimento pré-publicação (resumo, sem versionamento)

- 2026-10-06 — base mínima (musl/busybox/dash, RAM, serial+HMDI).
- 2026-10-18 — Wi-Fi embutido funcional (driver `ssv6x5x` +
  wpa_supplicant); v3 copy-to-RAM (initramfs + 2 partições + SSH 3229).
- 2026-10-19 — unlock de hardware pós-rede (lima/hantro/vdec/rga/
  thermal/cpufreq), rota métrica Wi-Fi primário, guardião de rota,
  fonte grande no console.
- 2026-12-07/08 — migração para kernel próprio Linux 7.3.8
  (sem Armbian), correção do hang de early-boot ARM32 (bug 219089),
  SMP 4 CPUs, U-Boot próprio.
- 2026-12-09 — áudio/HDMI/IR/USB validados; cpuidle WFI próprio
  (suspend via PSCI não retorna neste firmware).
- 2026-12-10 — boot limpo, soak 10/10, warm reboot resolvido
  (TPL nativo + prioridade CRU 200).
