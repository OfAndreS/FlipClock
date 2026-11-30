<div align="center">
  <img width="128" height="128" alt="FlipClock" src="assets/icon.png" />
  <h1>FlipClock</h1>
</div>

<br>

-----

<div align="center">
  <strong>Cronômetro e Timer 3D em estilo Flip Clock com interface Liquid Glass, estatísticas completas com grupos e sincronização via GitHub Gist privado.</strong>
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
|O FlipClock (v2.1) é uma aplicação multiplataforma (Desktop & Android) desenvolvida com Electron, Capacitor, React, TypeScript e Vite que combina a estética tátil de um relógio flip mecânico em 3D com uma interface translúcida em Liquid Glass. Projetado para sessões de foco e produtividade, o aplicativo oferece modos de Pomodoro, Deep Work, Sprint, Timer e Cronômetro, síntese local de sons ambientes 100% offline via Web Audio API, painel completo de estatísticas por grupos e sincronização gratuita entre Linux (Zorin OS), Windows 11 e Android através de um GitHub Gist privado.|

<br>

-----

<br>

| **Funcionalidades** |
|---|
| <p align="justify"> Modos & Presets: <br> <br> - Suporte a <strong>Pomodoro</strong> (<code>25 · 5 · 15 min</code>), <strong>Deep Work</strong> (<code>50 · 10 · 20 min</code>), <strong>Sprint</strong> (<code>15 · 3 · 10 min</code>), <strong>Timer</strong> personalizável e <strong>Cronômetro</strong> progressivo. Permite criar e remover presets personalizados, auto-iniciar a próxima fase e alternar entre o formato padrão <code>00:00</code> e <code>00:00:00</code> (com segundos). </p> |
| <p align="justify"> Interface Liquid Glass & Otimização: <br> <br> - 8 paletas de cor (<code>Obsidian</code>, <code>Aurora</code>, <code>Frost</code>, <code>Amber</code>, <code>Amethyst</code>, <code>Rose</code>, <code>Emerald</code> e <code>Graphite</code>), barra inferior compacta (<code>•••</code>) expansível em cápsula com botões circulares, modo <strong>sempre no topo</strong>, barra superior minimalista arrastável e <strong>3 níveis de otimização locais por máquina</strong> (<code>Completo</code> · <code>Equilibrado</code> · <code>Ultra Eco</code>) com pausa automática de animações em segundo plano e opção de desativar aceleração GPU (<code>0 MB VRAM</code>). </p> |
| <p align="justify"> Imersão & Áudio 100% Offline: <br> <br> - Sons ambientes de <strong>Brown Noise</strong>, <strong>Chuva</strong>, <strong>Pink Noise</strong> e <strong>Oceano</strong> sintetizados localmente via Web Audio API, com controle de volume e modo <strong>Só em foco</strong>. Inclui clique mecânico opcional do flip, alerta suave de conclusão e notificação nativa do sistema. </p> |
| <p align="justify"> Grupos & Estatísticas em Tela Cheia: <br> <br> - Grupos personalizáveis com cores (<em>Trabalho</em>, <em>Estudando</em>, <em>Pessoal</em>, <em>Leitura</em>, etc.) com troca rápida no topo do relógio. Painel analítico com recortes (<code>Hoje</code> · <code>7 dias</code> · <code>30 dias</code> · <code>1 ano</code>), navegação por períodos, comparativo percentual, gráficos empilhados por grupo, donut, heatmap de constância (30 dias e 52 semanas), recordes pessoais e histórico com nota rápida por sessão. </p> |
| <p align="justify"> Relatórios & Backups: <br> <br> - Exportação nativa em <strong>CSV</strong> (Excel / LibreOffice / Python), <strong>Relatório Markdown</strong> (<code>.md</code>) e <strong>Backup JSON</strong> com importação e merge inteligente (incluindo Share Sheet nativo no Android). </p> |
| <p align="justify"> Sincronização Multiplataforma (GitHub Gist Privado): <br> <br> - Sincroniza sessões, grupos, presets e configurações entre <strong>Zorin OS</strong>, <strong>Windows 11</strong> e <strong>Android</strong> com merge inteligente por ID (sem sobrescrever registros) e funcionamento offline-first. </p> |
| <p align="justify"> Modo Mobile / Relógio de Mesa (Android): <br> <br> - Layout responsivo em retrato e paisagem com suporte a <code>safe-area</code>, botão <strong>Manter tela acesa</strong> (<em>Keep Awake</em>), reconciliação de tempo ao voltar do segundo plano, notificações locais agendadas para o fim das fases e suporte ao botão Voltar nativo do Android. </p> |

<br>

-----

<br>

## **Estrutura do Projeto**
<br>

```bash
FlipClock/
├── .github/
│   └── workflows/
│       └── build.yml                       # Pipeline CI/CD para gerar instaladores Linux, Windows e APK Android.
├── android/                                # Projeto nativo Android (Capacitor + Gradle) para gerar o APK.
├── assets/
│   └── icon.png                            # Ícone oficial do aplicativo.
├── electron/
│   ├── main.ts                             # Processo principal do Electron, janela, persistência e sync Gist.
│   └── preload.ts                          # Ponte segura IPC entre Electron e a interface React.
├── scripts/
│   ├── generate-android-icons.mjs          # Gera ícones mipmap/adaptativos e splash screens escuras do Android.
│   ├── generate-icon.mjs                   # Script gerador do ícone PNG em Liquid Glass.
│   ├── install-zorin-shortcut.sh           # Instala atalho nativo no menu de aplicativos do Zorin OS.
│   └── rename-cjs.mjs                      # Renomeia saída compilada do Electron para CommonJS (.cjs).
├── src/
│   ├── audio/
│   │   ├── ambientEngine.ts                # Síntese offline de sons ambientes via Web Audio API.
│   │   └── soundEngine.ts                  # Efeitos sonoros de clique mecânico do flip e alerta de conclusão.
│   ├── components/
│   │   ├── AmbientPanel.tsx                # Painel de controle dos sons ambientes e volume.
│   │   ├── ControlDock.tsx                 # Cápsula inferior expansível de controles.
│   │   ├── FlipDigit.tsx / .css            # Cartão de dígito com animação 3D de flip.
│   │   ├── GlassSwitch.tsx                 # Componente de switch em estilo Liquid Glass.
│   │   ├── PresetsPanel.tsx                # Gerenciamento de modos, fases e presets personalizados.
│   │   ├── StatsOverlay.tsx                # Tela cheia de estatísticas, gráficos, heatmap e exportação.
│   │   ├── SyncSheet.tsx                   # Interface de conexão e status do GitHub Gist Sync.
│   │   └── ThemesPanel.tsx                 # Seletor de paletas Liquid Glass e preferências visuais/sonoras.
│   ├── data/
│   │   └── defaults.ts                     # Presets, grupos e configurações padrão da aplicação.
│   ├── hooks/
│   │   └── useFlipClockEngine.ts           # Engine principal do cronômetro, sessões, estado e sincronização.
│   ├── platform/
│   │   ├── gistSync.ts                     # Motor de sincronização GitHub Gist para Android/Web.
│   │   └── index.ts                        # Abstração unificada Electron vs Android (notificações, arquivos, wake lock).
│   ├── styles/
│   │   └── liquid-glass.css                # Estilização global, paletas, efeitos Liquid Glass e responsividade mobile.
│   ├── themes/
│   │   ├── liquid-glass/                   # Implementação do tema Liquid Glass.
│   │   └── registry.ts                     # Registro modular de temas do relógio.
│   ├── types/
│   │   ├── app.ts                          # Definições de tipos de domínio, sessões, presets e sync.
│   │   └── electron.d.ts                   # Tipagem da API exposta pelo preload do Electron.
│   ├── utils/
│   │   └── reportExport.ts                 # Geração de relatórios CSV, Markdown e Backup JSON.
│   ├── App.tsx                             # Componente raiz da interface, controles mobile e atalhos de teclado.
│   └── main.tsx                            # Ponto de entrada React.
├── capacitor.config.ts                     # Configuração do Capacitor (appId, webDir, StatusBar e notificações).
├── index.html                              # Documento HTML base do Vite.
├── LICENSE                                 # Licença MIT do projeto.
├── package.json                            # Dependências, scripts e configuração do electron-builder.
├── tsconfig.json                           # Configuração TypeScript do renderer.
├── tsconfig.electron.json                  # Configuração TypeScript do processo Electron.
└── vite.config.ts                          # Configuração de build e servidor de desenvolvimento Vite.
```

<br>

## **Tecnologias**

<br>

| Ferramenta | Descrição |
|-----------|----------------------------------------------------------------|
| **Electron** | Runtime desktop multiplataforma para execução nativa no Linux e Windows com integração ao sistema. |
| **Capacitor** | Ponte nativa para empacotar o mesmo frontend em aplicativo Android (`.apk`) com notificações locais, Keep Awake, StatusBar e Share Sheet. |
| **React** | Biblioteca utilizada para construir a interface reativa, painéis e visualização de estatísticas. |
| **TypeScript** | Tipagem estática aplicada tanto no renderer quanto no processo principal do Electron. |
| **Vite** | Bundler e servidor de desenvolvimento rápido para o frontend. |
| **Web Audio API** | Síntese local de ruídos ambientes (Brown, Pink, Chuva, Oceano) e efeitos mecânicos 100% offline. |
| **Lucide React** | Biblioteca de ícones minimalistas utilizada nos controles e painéis da interface. |
| **Electron Builder** | Empacotamento de instaladores nativos (`.AppImage`, `.deb`, `.exe` e portátil) e automação via GitHub Actions. |

<br>

## **Como Executar**

<br>

Para ter uma cópia local deste projeto e executá-lo, siga os passos abaixo.

<details>
  <summary><strong>Pré-requisitos</strong></summary>

  - Você vai precisar do **Node.js** (versão 20 ou superior) e **npm** instalados na sua máquina.
  - Você vai precisar do **Git** instalado na sua máquina para clonar o repositório.
  - Opcional: um Personal Access Token do GitHub (permissão `gist`) caso queira ativar a sincronização em nuvem.

</details>

<details>
  <summary><strong>Rodando a Aplicação</strong></summary>

<br>

1 ) **Clone o repositório:**

```bash
git clone https://github.com/OfAndreS/FlipClock.git
```

2 ) **Navegue até o diretório do projeto:**

```bash
cd FlipClock
```

3 ) **Instale as dependências:**

```bash
npm install
```

4 ) **Execute o aplicativo:**

```bash
# Compila e abre o aplicativo desktop
npm run start

# Ou em modo de desenvolvimento com hot-reload
npm run dev:electron
```

</details>

<details>
  <summary><strong>Instalação no Zorin OS / Linux</strong></summary>

<br>

**Opção 1 — Atalho direto no menu de aplicativos (recomendado):**

Execute uma única vez na pasta do projeto:

```bash
./scripts/install-zorin-shortcut.sh
```

Depois, abra pelo menu iniciar procurando por **FlipClock** (você pode fixá-lo na barra de tarefas).

**Opção 2 — Gerar pacote `.AppImage` ou `.deb`:**

```bash
npm run dist:linux
```

Os instaladores serão gerados em `release/`.

</details>

<details>
  <summary><strong>Instalação no Windows 11 & GitHub Actions</strong></summary>

<br>

**Gerando localmente no Windows 11:**

```bash
npm install
npm run dist:win
```

Gera o instalador `.exe` e a versão portátil em `release/`.

**Ou automaticamente via GitHub Actions:**

O workflow [`.github/workflows/build.yml`](.github/workflows/build.yml) gera os instaladores de **Linux**, **Windows 11** e o **APK do Android** na nuvem automaticamente ao disparar o workflow manualmente (`workflow_dispatch`) ou publicar uma tag `v*`.

</details>

<details>
  <summary><strong>Instalação no Android (APK via GitHub Actions)</strong></summary>

<br>

**1 ) Baixando o APK gerado na nuvem (não precisa instalar Android Studio no PC):**

1. Abra a aba **Actions** do repositório no GitHub e selecione **Build FlipClock (Linux, Windows & Android)**.
2. Clique em **Run workflow** na branch `main` (ou abra a execução gerada por uma tag `v*`).
3. Ao finalizar o job **`build-android`**, baixe o artefato **`FlipClock-Android`** pelo celular (ou transfira o arquivo para o aparelho).
4. Descompacte o `.zip` e toque em **`FlipClock-Android.apk`**.
5. Na primeira instalação, o Android solicitará permissão para **Instalar apps desconhecidos** no navegador ou gerenciador de arquivos — ative e confirme.

**2 ) Compilando localmente (opcional, requer Java 21 + Android SDK):**

```bash
npm install
npm run dist:android
```

O APK será gerado em `android/app/build/outputs/apk/debug/app-debug.apk`.

**3 ) (Opcional) Assinatura fixa para atualizar sempre por cima sem reinstalar:**

Sem uma keystore fixa, o CI gera um APK `debug` com assinatura temporária a cada execução (o que exige desinstalar a versão anterior antes de instalar a nova). Para assinar todas as futuras versões com a mesma chave e atualizar direto por cima mantendo seus dados locais:

1. Gere uma chave uma única vez (em qualquer máquina com Java):
   ```bash
   keytool -genkey -v -keystore flipclock-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias flipclock
   base64 -w 0 flipclock-release.jks
   ```
2. No GitHub, vá em **Settings → Secrets and variables → Actions** e adicione:
   - `ANDROID_KEYSTORE_BASE64` *(saída do comando `base64` acima)*
   - `ANDROID_KEYSTORE_PASSWORD`
   - `ANDROID_KEY_ALIAS` *(ex: `flipclock`)*
   - `ANDROID_KEY_PASSWORD`

Com esses secrets configurados, o workflow passa a gerar automaticamente o **`FlipClock-Android.apk` em modo `release` assinado**.

</details>

<details>
  <summary><strong>Como Atualizar em Outros Dispositivos (Zorin OS, Windows 11 & Android)</strong></summary>

<br>

**1 ) Publicando uma nova versão (no PC principal):**

```bash
git add .
git commit -m "feat(): descrição da atualização"
git tag -a v2.2.0 -m "Release v2.2.0"
git push origin main --follow-tags
```

> Ao enviar uma tag `v*` (ou clicar em **Run workflow** na aba **Actions**), o **GitHub Actions** gera automaticamente os pacotes **`FlipClock-Linux`** (`.deb` / `.AppImage`), **`FlipClock-Windows`** (`.exe` instalador e portátil) e **`FlipClock-Android`** (`.apk`).

**2 ) Atualizando no Linux / Zorin OS (PC ou Notebook):**

- Se você usa o atalho local do repositório:

```bash
cd /caminho/para/FlipClock
git pull origin main
./scripts/install-zorin-shortcut.sh
```

- Ou, se prefere o pacote pronto, baixe o artefato **`FlipClock-Linux`** na aba **Actions** do GitHub e instale o `.deb` / `.AppImage` por cima.

**3 ) Atualizando no Windows 11:**

- **Via GitHub Actions (mais prático):** baixe o artefato **`FlipClock-Windows`** na aba **Actions** e execute o instalador `.exe` por cima (ou substitua o executável portátil).
- **Localmente (se tiver o repositório clonado no Windows):**

```powershell
git pull origin main
npm run dist:win
```

**4 ) Atualizando no Android (sem keystore fixa — reinstalação limpa):**

> **Por que precisa desinstalar antes?** Sem uma keystore fixa configurada nos Secrets do GitHub, cada build no Actions gera uma assinatura `debug` temporária diferente. Se você tentar instalar o APK novo por cima do antigo, o Android exibirá um erro de conflito de pacote/assinatura.

Siga este passo a passo sempre que quiser atualizar o app no celular:

1. **Salve seus dados antes de desinstalar:**
   - **Se usa GitHub Gist Sync (recomendado):** abra o FlipClock no celular → **Estatísticas → ícone de Nuvem → Sincronizar agora** e aguarde a confirmação do último sync.
   - **Se não usa Gist Sync:** abra **Estatísticas → Exportar → Backup JSON** e salve o arquivo `.json` no celular (ou Google Drive).
2. **Baixe o novo APK:**
   - No GitHub, abra **Actions → Build FlipClock (Linux, Windows & Android)**.
   - Abra a execução mais recente (ou clique em **Run workflow** na branch `main` para gerar um build novo).
   - Baixe o artefato **`FlipClock-Android`** pelo celular e descompacte o `.zip` para obter o **`FlipClock-Android.apk`**.
3. **Desinstale a versão antiga:**
   - Pressione e segure o ícone do **FlipClock** no celular → **Desinstalar** (isso remove o pacote com a assinatura antiga).
4. **Instale a versão nova:**
   - Toque no novo **`FlipClock-Android.apk`** baixado (se o Android pedir, libere novamente *"Instalar apps desconhecidos"*).
5. **Restaure seus dados:**
   - **Com GitHub Gist Sync:** abra o FlipClock → **Estatísticas → ícone de Nuvem**, cole seu token do GitHub (`gist`) e clique em **Conectar** — todas as sessões, grupos, presets e configurações voltam automaticamente.
   - **Com Backup JSON:** abra **Estatísticas → Exportar → Importar Backup JSON** e selecione o arquivo salvo no passo 1.

*(Caso configure no futuro uma keystore fixa nos Secrets do GitHub, conforme a seção **Instalação no Android**, os passos 1, 3 e 5 não serão mais necessários — bastará instalar o novo APK direto por cima).*

> **Seus dados estão seguros:** no Desktop, sessões, grupos, presets, o token do GitHub Gist e o nível de otimização (`flipclock-device-prefs.json`) permanecem intactos após a atualização. Com o GitHub Gist Sync ativo, todos os dispositivos (Linux, Windows e Android) mantêm o histórico sincronizado.

</details>

<details>
  <summary><strong>Sincronização via GitHub Gist Privado</strong></summary>

<br>

1 ) No GitHub, vá em **Settings → Developer settings → Personal access tokens → Tokens (classic)** e crie um token marcando apenas a permissão **`gist`**.

2 ) Abra o **FlipClock → Estatísticas → ícone de Nuvem**, cole o token e clique em **Conectar**.

3 ) O app cria automaticamente um **Gist privado** (`flipclock-sync.json`). Em outros dispositivos (**Linux**, **Windows 11** ou **Android**), basta colar o mesmo token — o Gist existente é localizado automaticamente.

4 ) O token fica salvo **somente no dispositivo local** (`flipclock-sync-config.json` no Desktop / armazenamento local de preferências no Android) e nunca é enviado para a nuvem.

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
