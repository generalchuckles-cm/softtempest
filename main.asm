[BITS 16]
[ORG 0x7C00]

; Memory addresses for our 3 Synth Voices
v1_code  equ 0x0500    ; Holds the Scancode of the key pressed
v1_step  equ 0x0501    ; Holds the frequency step
v1_phase equ 0x0503    ; Holds the current position of the sound wave

v2_code  equ 0x0505
v2_step  equ 0x0506
v2_phase equ 0x0508

v3_code  equ 0x050A
v3_step  equ 0x050B
v3_phase equ 0x050D

start:
    cli             
    xor ax, ax
    mov ds, ax      
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00

    ; 1. Clear our synth memory to 0
    cld
    mov di, 0x0500
    mov cx, 10
    rep stosw

    ; 2. Hook Timer (IRQ 0)
    mov word[0x0020], isr_timer
    mov word [0x0022], cs

    ; 3. Hook Keyboard (IRQ 1)
    mov word[0x0024], isr_keyboard
    mov word [0x0026], cs

    ; 4. Lock the PIT Timer to 10,000 Hz (Divider = 119 = 0x0077)
    ; This gives us the high-speed tick needed for software audio mixing.
    mov al, 0x34    ; Rate generator mode
    out 0x43, al
    mov al, 0x77    ; LSB
    out 0x40, al
    mov al, 0x00    ; MSB
    out 0x40, al

    sti             

main_loop:
    hlt             ; CPU sleeps until 10kHz timer wakes it
    jmp main_loop

; ---------------------------------------------------------
; KEYBOARD ISR (The Polyphonic Allocator)
; ---------------------------------------------------------
isr_keyboard:
    pusha
    
    in al, 0x60       ; Read the keyboard scancode
    test al, 0x80     ; Is it a Key Release?
    jnz .key_released

.key_pressed:
    mov ah, al        ; Save original scancode

    ; Bounds check: Ignore keys outside our QWERTY piano map (0x10 to 0x25)
    cmp al, 0x10
    jb .done
    cmp al, 0x25
    ja .done

    ; Calculate table index
    sub al, 0x10
    xor bx, bx
    mov bl, al
    shl bx, 1         ; Multiply by 2 (because words are 2 bytes)
    
    ; Grab the frequency step from our table
    mov dx, word [freq_table + bx]
    cmp dx, 0
    je .done          ; If table says 0, it's not a piano key.

    ; Prevent double-triggering if key is held
    cmp[v1_code], ah
    je .done
    cmp [v2_code], ah
    je .done
    cmp [v3_code], ah
    je .done

    ; Find an empty synth voice and assign the note!
    cmp word [v1_step], 0
    jne .try_v2
    mov [v1_code], ah
    mov [v1_step], dx
    mov word[v1_phase], 0
    jmp .done
.try_v2:
    cmp word[v2_step], 0
    jne .try_v3
    mov [v2_code], ah
    mov [v2_step], dx
    mov word [v2_phase], 0
    jmp .done
.try_v3:
    cmp word [v3_step], 0
    jne .done
    mov [v3_code], ah
    mov [v3_step], dx
    mov word [v3_phase], 0
    jmp .done

.key_released:
    ; Strip the release bit so we can match the original make code
    and al, 0x7F      

    ; Free up whichever voice was playing this key
    cmp [v1_code], al
    jne .rel_v2
    mov word [v1_step], 0
    mov word [v1_phase], 0
    mov byte [v1_code], 0
.rel_v2:
    cmp[v2_code], al
    jne .rel_v3
    mov word [v2_step], 0
    mov word [v2_phase], 0
    mov byte [v2_code], 0
.rel_v3:
    cmp [v3_code], al
    jne .done
    mov word [v3_step], 0
    mov word [v3_phase], 0
    mov byte [v3_code], 0

.done:
    mov al, 0x20      ; Acknowledge Keyboard PIC
    out 0x20, al
    popa
    iret

; ---------------------------------------------------------
; TIMER ISR (The 10kHz DDS Audio Mixer & RF Blaster)
; ---------------------------------------------------------
isr_timer:
    pusha

    ; Mix Voice 1
    mov ax, [v1_step]
    add [v1_phase], ax
    mov bx,[v1_phase]

    ; Mix Voice 2 (ORing the phases mathematically merges the square waves)
    mov ax, [v2_step]
    add [v2_phase], ax
    or bx,[v2_phase]

    ; Mix Voice 3
    mov ax, [v3_step]
    add [v3_phase], ax
    or bx, [v3_phase]

    ; If NO waves are currently at their peak, skip the RF burst
    test bx, 0x8000
    jz .skip_noise

    ; --- THE RF BURST ---
    ; This loops 15 times, creating a perfectly timed microsecond 
    ; EMI pulse over the motherboard bus to transmit our mixed audio!
    mov cx, 15
.make_noise:
    in al, 0x64
    out 0x80, al
    loop .make_noise

.skip_noise:
    mov al, 0x20      ; Acknowledge Timer PIC
    out 0x20, al
    popa
    iret

; ---------------------------------------------------------
; FREQUENCY LOOKUP TABLE (Direct Digital Synthesis Steps)
; Maps keys 0x10 (Q) to 0x25 (K). 0 means it's not a piano key.
; ---------------------------------------------------------
freq_table:
    dw 0          ; Q (0x10)
    dw 1811       ; W - C#4
    dw 2033       ; E - D#4
    dw 0          ; R
    dw 2417       ; T - F#4
    dw 2714       ; Y - G#4
    dw 3046       ; U - A#4
    dw 0          ; I
    dw 0          ; O
    dw 0          ; P
    dw 0          ;[
    dw 0          ; ]
    dw 0          ; Enter
    dw 0          ; LCtrl
    dw 1709       ; A - C4
    dw 1919       ; S - D4
    dw 2154       ; D - E4
    dw 2282       ; F - F4
    dw 2561       ; G - G4
    dw 2875       ; H - A4
    dw 3227       ; J - B4
    dw 3419       ; K - C5

; Bootloader Padding
times 510-($-$$) db 0
dw 0xAA55
