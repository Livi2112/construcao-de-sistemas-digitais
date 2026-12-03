# Sistema de Monitoramento Digital de Temperatura: Manual

## 1. Hardware
Placa Nexys A7-100T: sensor ADT7420 interno (I2C, endereço 0x4B), teclado USB na porta USB HID (visto pela FPGA como PS/2), porta USB-UART e 8 displays de 7 segmentos.

## 2. Montagem no Vivado
1. Criar projeto para a peça `xc7a100tcsg324-1`.
2. Adicionar `src/*.sv` (Design Sources), `constraints/nexys_a7.xdc` e `sim/tb_temp_monitor.sv` (Simulation Sources).
3. Top de síntese: `temp_monitor`. Top de simulação: `tb_temp_monitor`.
4. Simulação: *Run Behavioral Simulation* e depois `run all` (ou, na pasta do projeto, `vivado -mode batch -source sim/run_sim.tcl`). O testbench confere tudo sozinho e termina com `RESULTADO: PASSOU` ou `FALHOU`. São cerca de 0,2 s de tempo simulado, o que pode levar alguns minutos.
5. Gerar o bitstream e programar a placa.

## 3. Operação
**Reset (BTNC):** set point 25,0 °C, faixa 24,0 a 26,0 °C; tempo, extremos e histórico zerados.

**Terminal serial:** 115200 baud, 8 bits, sem paridade, 1 stop bit.

**Configurar o set point:**

| Tecla | Função |
|---|---|
| 0 a 9 (fileira superior ou teclado numérico) | digita o valor (até 2 dígitos inteiros) |
| `,` ou `.` | separa a casa decimal (1 dígito) |
| ENTER | confirma |
| BACKSPACE | apaga o último caractere |
| ESC | cancela |

Exemplos: `2` `7` ENTER define 27,0 °C; `2` `2` `,` `5` ENTER define 22,5 °C. Faixa aceita: 1,0 a 98,9 °C; valores fora dela são ignorados. A histerese (±1,0 °C) acompanha o set point.

**Displays:**

| Condição | 4 displays da esquerda | Atuação emulada |
|---|---|---|
| Acima da faixa | traços superiores | resfriar |
| Dentro da faixa (limites inclusos) | traços centrais | nenhuma |
| Abaixo da faixa | traços inferiores | aquecer |
| Sem leitura do sensor | apagados | |

Os 4 da direita mostram a temperatura (`XX,X`). Durante a digitação, os da esquerda mostram o valor digitado.

**Mensagens UART** (instante em HH:MM:SS desde o reset):

```
[00:00:00] Temperatura dentro da faixa: 25,0C
[00:00:00] Nova temperatura maxima 25,0C
[00:00:00] Nova temperatura minima 25,0C
[00:01:12] Novo set point (+/-1C): 27,0C
[00:01:12] Temperatura abaixo da faixa: 25,3C
```

## 4. Arquitetura

```
teclado -> ps2_filter -> ps2_controller -> hist_changer -> set point / limites
ADT7420 <-> I2C_master -> conversor_temperatura -> bcd_to_decimal -> temperature
temperature + limites -> status_monitor --\
temperature -----------> min_max ----------+-> log_queue -> logger -> uart_tx -> PC
elapsed_time (HH:MM:SS) ------------------/
elapsed_time (1 s) ----> shift_reg (FIFO de 100 pontos)
clock_div -> display7seg_controller (hex_to_7seg, decoder)
vga_controller (a implementar)
```

| Módulo | Função |
|---|---|
| `temp_monitor` | top: interconexão, reset, registro da amostra |
| `I2C_master` | FSM que lê os 2 bytes de temperatura a cada ~0,5 s |
| `conversor_temperatura` | 13 bits do sensor para BCD em décimos; limita a 0,0..99,9 |
| `hist_changer` | interpreta o teclado; guarda set point e limites |
| `status_monitor` | FSM: INIT, ABAIXO, NORMAL, ACIMA |
| `min_max` | temperaturas extremas |
| `elapsed_time` | tempo desde o reset |
| `shift_reg` | histórico em FIFO |
| `log_queue` | guarda eventos simultâneos até a UART ficar livre |
| `logger` / `uart_tx` | monta a linha e transmite em 8N1 |

**Escala de tempo do gráfico:** 1 ponto por segundo, 100 pontos (janela de 100 s). O ponto 101 descarta o mais antigo.

**Interface para o VGA:** `temperature`, `set_point`, `limit_low`, `limit_high`, `status` (1 abaixo, 2 normal, 3 acima), `min_temp`, `max_temp`, `time_bcd`, `history` (`history[10*i +: 10]`, i = 0 é o mais recente) e `history_count`. Temperaturas em décimos de grau.

## 5. Limitações
- VGA ainda não implementado.
- Temperaturas negativas aparecem como 0,0 °C.
- O bit de paridade do PS/2 não é verificado.
- Sem histerese adicional na troca de status: uma leitura oscilando no limite gera um log a cada troca.
