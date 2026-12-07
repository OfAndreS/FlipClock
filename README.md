<div align="center">
  <img width="128" height="128" alt="FlipClock" src="assets/icon.png" />
  <h1>FlipClock</h1>
</div>

<br>

-----

<div align="center">
  <strong>Cronômetro e Timer 3D em estilo Flip Clock com interface Liquid Glass, áudio nativo offline, estatísticas completas com grupos e sincronização via GitHub Gist privado.</strong>
</div>

<br>

<div align="center">
  <img src="https://img.shields.io/github/license/OfAndreS/FlipClock?style=for-the-badge" alt="Licença">
  <img src="https://img.shields.io/github/stars/OfAndreS/FlipClock?style=for-the-badge" alt="Stars">
  <img src="https://img.shields.io/github/forks/OfAndreS/FlipClock?style=for-the-badge" alt="Forks">
  <img src="https://img.shields.io/github/last-commit/OfAndreS/FlipClock?style=for-the-badge" alt="Último Commit">
</div>

<br>

<p align="center">
  <a href="#estrutura-do-projeto">Estrutura do Projeto</a> •
  <a href="#tecnologias">Tecnologias</a> •
  <a href="#como-executar">Como Executar</a> •
  <a href="#licença">Licença</a>
</p>

-----

<br>

|**Sobre o Projeto**|
|-|
|O FlipClock (v3.0) é uma aplicação multiplataforma nativa (**Linux**, **Windows 11** e **Android**) desenvolvida em **Flutter & Dart** que combina a estética tátil de um relógio flip mecânico em 3D com uma interface translúcida em *Liquid Glass*. Projetado para sessões de foco e produtividade com consumo mínimo de RAM/CPU/GPU, o aplicativo oferece modos de Pomodoro, Deep Work, Sprint, Timer e Cronômetro, síntese procedural 100% offline de efeitos mecânicos e sons ambientes via **SoLoud**, Foreground Service nativo no Android, painel completo de estatísticas por grupos e sincronização gratuita entre dispositivos através de um **GitHub Gist privado**.|

<br>

-----

<br>

| **Funcionalidades** |
|---|
| <p align="justify"> Modos & Presets: <br> <br> - Suporte a <strong>Pomodoro</strong> (<code>25 · 5 · 15 min</code>), <strong>Deep Work</strong> (<code>50 · 10 · 20 min</code>), <strong>Sprint</strong> (<code>15 · 3 · 10 min</code>), <strong>Timer</strong> personalizável e <strong>Cronômetro</strong> progressivo. Permite criar e remover presets personalizados, auto-iniciar a próxima fase, pílula guiada de conclusão e alternar entre o formato padrão <code>00:00</code> e <code>00:00:00</code> (com segundos). </p> |
| <p align="justify"> Interface Liquid Glass & Otimização Nativa: <br> <br> - 8 paletas de cor (<code>Obsidian</code>, <code>Aurora</code>, <code>Frost</code>, <code>Amber</code>, <code>Amethyst</code>, <code>Rose</code>, <code>Emerald</code> e <code>Graphite</code>), barra inferior compacta (<code>•••</code>) expansível em cápsula, janela Desktop frameless redimensionável pelas bordas, modo <strong>sempre no topo</strong>, modo <strong>Relógio de Mesa / Imersivo</strong> (auto-oculta controles após 6s rodando) e <strong>3 níveis de otimização locais por dispositivo</strong> (<code>Completo</code> · <code>Equilibrado</code> · <code>Ultra Eco</code>) com pausa automática ao perder foco ou ser ocluído por jogos. </p> |
| <p align="justify"> Imersão & Áudio Nativo 100% Offline: <br> <br> - Sons ambientes em estéreo contínuo de <strong>Brown Noise</strong>, <strong>Chuva realista</strong> (com gotas 3D estéreo e ressonância acústica suave), <strong>Pink Noise</strong> e <strong>Oceano</strong> sintetizados em PCM-16 e reproduzidos via <strong>SoLoud + miniaudio</strong>, com fade suave, controle de volume, modo <strong>Só em foco</strong>, clique mecânico do flip, alerta harmônico de conclusão e notificações nativas (D-Bus no Linux, Toast no Windows e Canais agendados no Android). </p> |
| <p align="justify"> Grupos & Estatísticas em Tela Cheia: <br> <br> - Grupos personalizáveis com cores (<em>Trabalho</em>, <em>Estudando</em>, <em>Pessoal</em>, <em>Leitura</em>, etc.) com troca rápida no topo do relógio. Painel analítico com recortes (<code>Hoje</code> · <code>7 dias</code> · <code>30 dias</code> · <code>1 ano</code>), navegação por períodos, comparativo percentual, barras empilhadas por grupo com inspeção por toque, donut interativo, heatmap de constância (30 dias e 52 semanas), recordes pessoais e histórico com nota rápida editável por sessão. </p> |
| <p align="justify"> Relatórios & Backups: <br> <br> - Exportação nativa em <strong>CSV</strong> (UTF-8 BOM para Excel / LibreOffice), <strong>Relatório Markdown</strong> (<code>.md</code>) e <strong>Backup JSON</strong> com importação e merge inteligente (diálogo nativo no Desktop e Share Sheet nativo no Android). </p> |
| <p align="justify"> Sincronização Multiplataforma (GitHub Gist Privado): <br> <br> - Sincroniza sessões, grupos, presets e configurações entre <strong>Linux</strong>, <strong>Windows 11</strong> e <strong>Android</strong> com merge inteligente por ID + tombstones de exclusão (100% compatível com o <code>flipclock-sync.json</code> da v2.1) e funcionamento offline-first. </p> |
| <p align="justify"> Modo Mobile / Relógio de Mesa (Android): <br> <br> - <strong>Foreground Service nativo</strong> (<code>mediaPlayback|specialUse</code>) com cronômetro ao vivo na barra de status e botões <strong>Pausar/Retomar</strong>, <strong>Pular</strong> e <strong>Parar</strong> para manter timer e som ambiente vivos com a tela bloqueada, além de <strong>Keep Awake</strong> persistido, feedback háptico, gesto de arrastar para fechar painéis e botão Voltar nativo. </p> |

<br>

-----

<br>

## **Estrutura do Projeto**
<br>

```bash
FlipClock/
├── .github/
│   └── workflows/
│       └── build.yml                       # Pipeline CI/CD Flutter para gerar Linux (.deb/.tar.gz), Windows (.zip) e Android (.apk).
├── android/                                # Projeto nativo Android (Kotlin + Foreground Service + ícones adaptativos).
├── assets/
│   ├── fonts/                              # Família oficial Inter (Regular, Medium, SemiBold, Bold).
│   └── icon.png                            # Ícone oficial do aplicativo.
├── lib/
│   ├── core/
│   │   ├── audio/
│   │   │   ├── flip_audio_service.dart     # Motor de áudio nativo leve com flutter_soloud + idle auto-deinit.
│   │   │   └── sound_synthesizer.dart      # Sintetizador PCM-16 WAV em Dart puro (SFX + Brown/Chuva/Pink/Oceano).
│   │   ├── engine/
│   │   │   └── flip_clock_engine.dart      # Engine wall-clock do cronômetro, sessões, grupos, persistência e sync.
│   │   ├── models/
│   │   │   └── flipclock_models.dart       # Modelos de domínio, serialização v2/v3 e formatação.
│   │   ├── platform/
│   │   │   ├── android_foreground_service.dart # Ponte MethodChannel com o Foreground Service do Android.
│   │   │   ├── gist_sync_service.dart      # Sincronização GitHub Gist privado e algoritmo mergeStates.
│   │   │   └── notification_service.dart   # Notificações nativas (Linux D-Bus, Windows Toast, Android agendado).
│   │   ├── theme/
│   │   │   └── glass_palette.dart          # As 8 paletas Liquid Glass.
│   │   └── utils/
│   │       └── report_export.dart          # Exportação CSV, Markdown e Backup/Importação JSON.
│   ├── ui/
│   │   ├── themes/
│   │   │   └── liquid_glass_theme.dart     # Palco 3D Liquid Glass responsivo e filamento de progresso.
│   │   └── widgets/
│   │       ├── flip_digit.dart             # Dígito split-flap 3D com Matrix4 + RepaintBoundary.
│   │       ├── glass_components.dart       # TopBar, ControlDock responsivo, nota mobile e banner de conclusão.
│   │       ├── glass_panels.dart           # GlassDrawerShell, PresetsPanel, ThemesPanel e AmbientPanel.
│   │       ├── glass_switch.dart           # GlassSwitch e SegmentedGlass.
│   │       ├── liquid_glass_shell.dart     # Fundo Liquid Glass com orbs orgânicos e Auto-Idle.
│   │       ├── stats_overlay.dart          # Overlay de estatísticas em tela cheia, gráficos, heatmap e grupos.
│   │       └── sync_sheet.dart             # Cartão de configuração e status do GitHub Gist Sync.
│   └── main.dart                           # Entrypoint Flutter, janela Desktop frameless, PopScope e modo imersivo.
├── linux/                                  # Runner nativo GTK3 Linux Desktop.
├── windows/                                # Runner nativo Win32 Windows Desktop.
├── scripts/
│   └── install-zorin-shortcut.sh           # Compila em --release e instala atalho no menu do Zorin OS / Linux.
├── test/
│   └── widget_test.dart                    # Testes unitários e de widget (síntese WAV, sync, engine, desktop e mobile).
├── LICENSE                                 # Licença MIT do projeto.
└── pubspec.yaml                            # Dependências, versão e assets Flutter.
```

<br>

## **Tecnologias**

<br>

| Ferramenta | Descrição |
|-----------|----------------------------------------------------------------|
| **Flutter & Dart** | Framework nativo multiplataforma (Linux, Windows e Android) com renderização acelerada e baixo consumo de RAM/CPU. |
| **SoLoud (`flutter_soloud`)** | Motor de áudio C++ (miniaudio) de baixíssima latência reproduzindo sons sintetizados 100% em memória. |
| **Window Manager (`nativeapi`)** | Controle nativo de janela frameless, arraste, redimensionamento pelas bordas, Always on Top e detecção de foco/oclusão. |
| **Local Notifications** | Notificações nativas via D-Bus no Linux, Toast no Windows e canais/agendamento em background no Android. |
| **Kotlin Foreground Service** | Serviço nativo Android que mantém cronômetro e áudio ambiente ativos com a tela desligada e controles na notificação. |
| **Lucide Icons & Inter** | Ícones minimalistas e tipografia oficial `Inter` embutida para consistência visual em todas as plataformas. |

<br>

## **Como Executar**

<br>

<details>
  <summary><strong>Pré-requisitos (para compilar localmente)</strong></summary>

  - **Flutter SDK 3.50+** (Dart 3.14+).
  - No Linux Desktop: `sudo apt install clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev`.
  - Opcional: um Personal Access Token do GitHub (permissão `gist`) caso queira ativar a sincronização em nuvem.

</details>

<details>
  <summary><strong>Rodando a Aplicação</strong></summary>

<br>

```bash
git clone https://github.com/OfAndreS/FlipClock.git
cd FlipClock
flutter pub get

# Linux Desktop (modo release otimizado)
flutter run -d linux --release

# Ou compilar o bundle release
flutter build linux --release
./build/linux/x64/release/bundle/flipclock
```

</details>

<details>
  <summary><strong>Instalação no Zorin OS / Linux</strong></summary>

<br>

**Opção 1 — Atalho direto no menu de aplicativos (compilação local):**

```bash
./scripts/install-zorin-shortcut.sh
```

**Opção 2 — Pacote `.deb` ou `.tar.gz` via GitHub Actions:**

1. Abra a aba **Actions → Build FlipClock (Linux, Windows & Android)**.
2. Baixe o artefato **`FlipClock-Linux`** e instale o `.deb`:
   ```bash
   sudo apt install ./FlipClock-3.0.0-linux-x64.deb
   ```

</details>

<details>
  <summary><strong>Instalação no Windows 11 & Android (via GitHub Actions)</strong></summary>

<br>

O workflow [`.github/workflows/build.yml`](.github/workflows/build.yml) gera automaticamente:
- **`FlipClock-Linux`** (`.deb` + `.tar.gz`)
- **`FlipClock-Windows`** (`.zip` portátil com `flipclock.exe`)
- **`FlipClock-Android`** (`FlipClock-Android.apk` pronto para instalar no celular)

**Para instalar no Android:**
1. Abra a aba **Actions** do repositório, selecione a execução mais recente e baixe o artefato **`FlipClock-Android`**.
2. Descompacte o `.zip` e toque em **`FlipClock-Android.apk`** (ative *Instalar apps desconhecidos* se solicitado).
3. *(Opcional)* Para atualizar sempre por cima sem reinstalar, mantenha os Secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` e `ANDROID_KEY_PASSWORD` configurados em **Settings → Secrets and variables → Actions**.

</details>

<details>
  <summary><strong>Sincronização via GitHub Gist Privado</strong></summary>

<br>

1 ) No GitHub, vá em **Settings → Developer settings → Personal access tokens → Tokens (classic)** e crie um token marcando apenas a permissão **`gist`**.

2 ) Abra o **FlipClock → Estatísticas → ícone de Nuvem**, cole o token e clique em **Conectar**.

3 ) O app cria ou localiza automaticamente o **Gist privado** (`flipclock-sync.json`) — 100% compatível com dados existentes da v2.1. Em outros dispositivos (**Linux**, **Windows 11** ou **Android**), basta colar o mesmo token.

</details>

<details>
  <summary><strong>Atalhos de Teclado</strong></summary>

<br>

| Tecla | Ação |
|-------|------|
| `Espaço` | Iniciar / Pausar |
| `R` | Reiniciar |
| `Esc` | Fechar estatísticas / painel / recolher barra |

</details>

<br>

## **Licença**

<br>

Este projeto está sob a licença **MIT**. Consulte o arquivo [LICENSE](LICENSE) para mais detalhes.
