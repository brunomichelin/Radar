# Radar de invasão (sonar) na Spartan-3E Starter Kit

A FPGA controla um micro servo **SG90** que varre 0–180°, dispara um sensor **HC-SR04** em cada ângulo e desenha na saída **VGA (640×480)** uma tela de sonar: grade polar, feixe com rastro de varredura, pontos vermelhos onde há objetos e leituras numéricas de distância e ângulo.

> **Status:** o código foi escrito sem acesso ao ISE nem a um simulador VHDL, então **ainda não foi sintetizado nem testado na placa**. Só a geometria da imagem (anéis, feixe, conversão polar → célula) foi validada com um modelo em Python. Se o ISE apontar algum erro ou warning estranho, é só me mandar a mensagem.

![prévia](previa_tela.png)

*Prévia aproximada gerada por um modelo em Python das mesmas equações (sem os números do canto). Não é uma captura da placa.*

---

## 1. Ligações

### Pinos (header J1 da placa)

| Sinal | Pino FPGA | Header J1 | Liga em |
|---|---|---|---|
| `servo_o` | B4 | FX2_IO1 | SG90, fio laranja (sinal) |
| `trig_o` | A4 | FX2_IO2 | HC-SR04 TRIG |
| `echo_i` | D5 | FX2_IO3 | HC-SR04 ECHO **através do divisor** |
| GND | — | pino GND do J1 | GND comum |

A ordem física dos pinos no soquete deve ser conferida no UG230 (seção *Six-Pin Accessory Headers*) e com multímetro: o manual diz que o 3,3 V fica no pino de baixo de cada soquete. **Descubra qual pino é o GND antes de ligar qualquer coisa.** Se preferir outro header, troque os `LOC` no `.ucf` (J2 = A6, B6, E7, F7; J4 = D7, C7, F8, E8).

### Esquema elétrico

```
 Fonte 5 V externa (4 pilhas AA ou fonte USB 5 V)
   ├────────────► HC-SR04  VCC
   ├────────────► SG90     fio vermelho
   └─ capacitor 220 µF entre 5 V e GND, perto do servo

 FPGA (J1)
   B4 (servo_o) ───────────────────────► SG90 fio laranja
   A4 (trig_o)  ───────────────────────► HC-SR04 TRIG
   D5 (echo_i)  ◄──┬── HC-SR04 ECHO
                   │         ECHO ──[ 1 kΩ ]──┬──► D5
                   │                          └──[ 2 kΩ ]── GND
   GND ─────────────► GND comum: fonte 5 V, SG90 marrom, HC-SR04 GND
```

Pontos importantes:

- **O ECHO do HC-SR04 sai com 5 V e os pinos da Spartan-3E são de 3,3 V.** O divisor 1 kΩ / 2 kΩ (≈ 3,3 V) é obrigatório; sem ele você pode danificar o pino da FPGA.
- **Não alimente o servo pelo 3,3 V do header.** O SG90 pode puxar centenas de mA no arranque. Use fonte externa de 5 V e **una os GNDs**.
- O TRIG (3,3 V da FPGA) e o sinal do servo (3,3 V) costumam ser aceitos pelos módulos alimentados com 5 V. Se o sensor não responder, use um conversor de nível.
- Fixe o HC-SR04 no braço do servo, olhando para fora. Com o servo em 0° o sensor deve apontar para a **direita** da tela; se estiver espelhado, use `SW0`.

---

## 2. Compilar e gravar (Xilinx ISE 14.7 WebPACK)

1. *New Project* com: Family **Spartan3E**, Device **XC3S500E**, Package **FG320**, Speed **-4**, Preferred Language **VHDL**.
2. Adicione todos os `.vhd` e o `radar_s3e.ucf`. O módulo de topo é `radar_top`.
3. *Generate Programming File* e grave pelo iMPACT (cabo USB da placa). A gravação fica na FPGA até desligar a placa.

Conecte o monitor VGA na placa antes de ligar.

---

## 3. Como testar, em etapas

1. **Só o VGA (sem servo e sem sensor).** Deve aparecer a grade azul e o feixe verde andando em passos de 2°. Sem sensor não há pontos, mas o feixe continua varrendo.
2. **Modo demonstração (`SW3` para cima).** A FPGA fabrica uma parede curva entre 50 e 114 cm e os pontos vermelhos aparecem sem sensor. Serve para validar a parte de vídeo.
3. **Servo.** Ligue o servo (fonte externa, GND comum) e confira se a amplitude bate com a tela. Se o servo "roncar" nos extremos, estreite a faixa em `servo_pwm.vhd` (`MIN_US`, `MAX_US`).
4. **Sensor.** Suba `SW1` (congela o ângulo): o radar mede sempre na mesma direção. Aponte para um objeto e compare com uma régua. Os 8 LEDs mostram a distância em cm (binário) e a tela mostra o número em amarelo.
5. **Radar completo.** Desligue `SW1` e `SW3` e deixe varrer. Uma meia-varredura leva uns 4 a 5 s.

### Controles

| Controle | Função |
|---|---|
| `BTN_SOUTH` | reset e limpa a tela |
| `BTN_EAST` | limpa só os alvos |
| `SW0` | inverte o sentido do servo (espelha a imagem) |
| `SW1` | congela o ângulo (modo teste do sensor) |
| `SW3` | modo demonstração (sem sensor) |
| `LED7..0` | última distância, em cm, em binário |

### Legenda da tela

| Cor | Significado |
|---|---|
| Azul | grade: anéis de 50, 100 e 150 cm; linhas a cada 30° |
| Verde | feixe atual e rastro pontilhado da varredura |
| Vermelho | objetos detectados (ficam até o mesmo ângulo ser medido de novo) |
| Amarelo (canto esq.) | distância em cm; `---` = sem eco no alcance |
| Ciano (canto dir.) | ângulo do feixe em graus |

---

## 4. Como funciona

```
        50 MHz
          │
 ┌────────▼────────┐  frame_tick   ┌──────────────┐  trig / echo   HC-SR04
 │    servo_pwm    ├──────────────►│  radar_ctrl  ├◄──────────────►
 │ PWM 20 ms, SG90 │◄──── ângulo ──┤ varredura +  │
 └────────┬────────┘               │ medição eco  │
          ▼                        └──────┬───────┘
        SG90                              │ (ângulo, cm, hit)
                                          ▼
                                  ┌──────────────┐ escreve  ┌────────────┐
                                  │ target_plot  ├─────────►│ target_ram │
                                  │ polar→célula │          │ BRAM 320×152│
                                  └──────────────┘          └─────┬──────┘
 ┌────────────┐  x, y, sync   ┌──────────────┐  lê alvos          │
 │ vga_timing ├──────────────►│ radar_video  │◄───────────────────┘
 └────────────┘               │ grade+feixe  ├──► VGA R, G, B, HS, VS
                              └──────────────┘
```

- **`servo_pwm`**: período de 20 ms, pulso de 544 a 2400 µs (mesma faixa da biblioteca Servo do Arduino) para 0–180° em 91 posições de 2°.
- **`radar_ctrl`**: a cada passo move o servo, espera 35 ms para ele assentar, dispara o HC-SR04 (pulso de 12 µs) e mede a largura do eco (58 µs = 1 cm). Só dispara com o eco anterior encerrado.
- **`target_plot`**: converte (ângulo, distância) em célula com seno/cosseno em ponto fixo, apaga o ponto antigo daquele ângulo e desenha um ponto 2×2 na memória.
- **`radar_video`**: pipeline de 5 estágios a 50 MHz. Anéis, linhas e feixe são calculados por pixel (r² = dx²+dy² e produtos com sen/cos); os alvos vêm da BRAM.
- **`vga_timing`**: 640×480, clock de pixel de 25 MHz gerado por clock-enable (um único domínio de clock), ≈ 59,5 Hz.
- Cada célula lógica tem 2×2 pixels (tela de 320×240), e **1 célula = 1 cm**.

Recursos estimados (sem síntese ainda): cerca de 3 das 20 Block RAMs e até ~10 dos 20 multiplicadores 18×18.

---

## 5. Parâmetros ajustáveis

| Onde | O que | Padrão |
|---|---|---|
| `servo_pwm` | `MIN_US`, `MAX_US`: faixa do pulso do servo | 544 / 2400 |
| `radar_ctrl` | `SETTLE_US`: espera após mover, antes do trigger | 35000 µs |
| `radar_ctrl` | `MAX_RANGE_CM`: alcance exibido | 150 cm |
| `radar_pkg` | `CX0`, `CY0`: centro do radar na tela | 160, 205 |
| `radar_video` | `LAT_W`: largura do feixe | 176 (≈ 1,4 célula) |

O alcance exibido (150 cm) é limitado pela escala 1 célula = 1 cm. Para 300 cm seria preciso dividir a distância por 2 em `target_plot` e redesenhar a grade em `radar_video`.

---

## 6. Limitações conhecidas

- O HC-SR04 tem feixe de ~15° e resolução de ~1 cm. Objetos finos, superfícies inclinadas ou macias (tecido) podem não aparecer.
- A saída VGA da placa tem 1 bit por canal, então são só 8 cores. O "brilho" do rastro é feito com pontilhado.
- No modo `SW1` (ângulo congelado) o ponto daquele ângulo é redesenhado a cada medida.

---

## 7. Arquivos

| Arquivo | Conteúdo |
|---|---|
| `radar_top.vhd` | topo: sincronizadores, modo demo, ligação dos módulos |
| `radar_ctrl.vhd` | FSM de varredura e medição do HC-SR04 |
| `servo_pwm.vhd` | PWM do SG90 |
| `target_plot.vhd` | polar → célula, apaga e desenha pontos |
| `target_ram.vhd` | memória de alvos (Block RAM) |
| `radar_video.vhd` | gerador de imagem do sonar |
| `vga_timing.vhd` | temporização VGA 640×480 |
| `bin2bcd.vhd` | binário → dígitos decimais |
| `radar_pkg.vhd` | constantes, tabela de seno e fonte de 7 segmentos |
| `radar_s3e.ucf` | pinagem e restrição de clock |
