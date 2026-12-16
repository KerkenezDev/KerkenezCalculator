; ============================================================================
; KerkenezCalculator (kcal.exe) — Pure 32-bit x86 NASM PE32 Calculator
; Zero C runtime. Zero heap allocations. Zero crates. Pure silicon.
; Assemble: nasm -f bin src/kcal.asm -o kcal.exe
; ============================================================================

BITS 32

IMAGE_BASE      equ 0x00400000
FILE_TYPE_CHAR  equ 2

; Stack frame layout (relative to EBP)
H_STDIN         equ -4
H_STDOUT        equ -8
IS_CONSOLE      equ -12
BYTES_IO        equ -16
QTMP            equ -24     ; 8-byte qword
DIGIT_INT       equ -28     ; 4-byte dword
IS_NEG          equ -32     ; 4-byte dword (low byte used)
CHAR_TMP        equ -36     ; 4-byte dword (low byte used)
EOF_FLAG        equ -40     ; 4-byte dword (low byte used)
OP_CHAR         equ -44     ; 4-byte dword (low byte used)
INBUF           equ -172    ; 128 bytes: [ebp-172 .. ebp-45]
OUTBUF          equ -236    ; 64 bytes:  [ebp-236 .. ebp-173]
OUTBUF_END      equ -172    ; one past end of OUTBUF

TEXT_RAW_SIZE   equ ((text_end - text_start + 0x1FF) & ~0x1FF)
RDATA_RAW_SIZE  equ ((rdata_end - rdata_start + 0x1FF) & ~0x1FF)

; ============================================================================
; PE32 Headers (512 bytes)
; ============================================================================
section .hdr start=0 vstart=IMAGE_BASE

dos_header:
    dw 0x5A4D                   ; e_magic = 'MZ'
    times 58 db 0
    dd 0x00000040               ; e_lfanew = 0x40

pe_signature:
    db 'P', 'E', 0, 0

coff_header:
    dw 0x014C                   ; Machine: IMAGE_FILE_MACHINE_I386
    dw 2                        ; NumberOfSections
    dd 0                        ; TimeDateStamp
    dd 0                        ; PointerToSymbolTable
    dd 0                        ; NumberOfSymbols
    dw 0x00E0                   ; SizeOfOptionalHeader (224 bytes)
    dw 0x0102                   ; Characteristics: EXECUTABLE_IMAGE | 32BIT_MACHINE

optional_header:
    dw 0x010B                   ; Magic: PE32
    db 1, 0                     ; Major/MinorLinkerVersion
    dd TEXT_RAW_SIZE            ; SizeOfCode
    dd RDATA_RAW_SIZE           ; SizeOfInitializedData
    dd 0                        ; SizeOfUninitializedData
    dd _start - IMAGE_BASE      ; AddressOfEntryPoint (0x1000)
    dd 0x1000                   ; BaseOfCode
    dd 0x2000                   ; BaseOfData
    dd IMAGE_BASE               ; ImageBase
    dd 0x1000                   ; SectionAlignment
    dd 0x0200                   ; FileAlignment
    dw 6, 0                     ; Major/MinorOperatingSystemVersion
    dw 0, 0                     ; Major/MinorImageVersion
    dw 6, 0                     ; Major/MinorSubsystemVersion
    dd 0                        ; Win32VersionValue
    dd 0x3000                   ; SizeOfImage
    dd 0x0200                   ; SizeOfHeaders
    dd 0                        ; CheckSum
    dw 3                        ; Subsystem: IMAGE_SUBSYSTEM_WINDOWS_CUI
    dw 0x0100                   ; DllCharacteristics: NX_COMPAT
    dd 0x10000                  ; SizeOfStackReserve
    dd 0x1000                   ; SizeOfStackCommit
    dd 0x10000                  ; SizeOfHeapReserve
    dd 0x1000                   ; SizeOfHeapCommit
    dd 0                        ; LoaderFlags
    dd 16                       ; NumberOfRvaAndSizes

data_directories:
    dd 0, 0                                                 ; [0]  Export
    dd import_dir - IMAGE_BASE, import_dir_end - import_dir ; [1]  Import
    times 10 dd 0, 0                                        ; [2..11]
    dd iat_kernel32 - IMAGE_BASE, iat_kernel32_end - iat_kernel32 ; [12] IAT
    times 3 dd 0, 0                                         ; [13..15]

section_text_hdr:
    db '.text', 0, 0, 0
    dd text_end - text_start    ; VirtualSize
    dd 0x1000                   ; VirtualAddress
    dd TEXT_RAW_SIZE            ; SizeOfRawData
    dd 0x0200                   ; PointerToRawData
    dd 0, 0
    dw 0, 0
    dd 0x60000020               ; CNT_CODE | MEM_EXECUTE | MEM_READ

section_rdata_hdr:
    db '.rdata', 0, 0
    dd rdata_end - rdata_start  ; VirtualSize
    dd 0x2000                   ; VirtualAddress
    dd RDATA_RAW_SIZE           ; SizeOfRawData
    dd 0x0200 + TEXT_RAW_SIZE   ; PointerToRawData
    dd 0, 0
    dw 0, 0
    dd 0x40000040               ; CNT_INITIALIZED_DATA | MEM_READ

    times 0x200 - ($ - $$) db 0

; ============================================================================
; .text Section — Executable Code
; ============================================================================
section .text follows=.hdr align=0x200 vstart=(IMAGE_BASE + 0x1000)

text_start:

_start:
    push ebp
    mov ebp, esp
    sub esp, 256

    push -10                    ; STD_INPUT_HANDLE
    call [iat_GetStdHandle]
    mov [ebp + H_STDIN], eax

    push -11                    ; STD_OUTPUT_HANDLE
    call [iat_GetStdHandle]
    mov [ebp + H_STDOUT], eax

    call [iat_GetCommandLineA]
    mov esi, eax

    ; Skip leading whitespace before argv[0]
.skip_lead:
    mov al, [esi]
    cmp al, ' '
    je .adv_lead
    cmp al, 9
    jne .chk_argv0_quote
.adv_lead:
    inc esi
    jmp .skip_lead

    ; Skip argv[0] (quoted or unquoted)
.chk_argv0_quote:
    cmp byte [esi], '"'
    jne .skip_unquoted
    inc esi
.skip_q_loop:
    mov al, [esi]
    test al, al
    jz .after_argv0
    inc esi
    cmp al, '"'
    jne .skip_q_loop
    jmp .after_argv0

.skip_unquoted:
    mov al, [esi]
    test al, al
    jz .after_argv0
    cmp al, ' '
    je .after_argv0
    cmp al, 9
    je .after_argv0
    inc esi
    jmp .skip_unquoted

.after_argv0:
    mov al, [esi]
    cmp al, ' '
    je .adv_arg_ws
    cmp al, 9
    jne .check_mode
.adv_arg_ws:
    inc esi
    jmp .after_argv0

.check_mode:
    cmp byte [esi], 0
    je .repl_init

    ; CLI one-shot mode
    call eval_and_print
    push eax
    call [iat_ExitProcess]

    ; Interactive REPL / Piped stdin mode
.repl_init:
    push dword [ebp + H_STDIN]
    call [iat_GetFileType]
    xor ecx, ecx
    cmp eax, FILE_TYPE_CHAR
    sete cl
    mov [ebp + IS_CONSOLE], ecx

.repl_loop:
    cmp dword [ebp + IS_CONSOLE], 0
    je .read_line
    push 2
    push str_prompt
    call write_stdout

.read_line:
    xor ebx, ebx                ; length in INBUF
    mov byte [ebp + EOF_FLAG], 0

.read_ch:
    lea eax, [ebp + BYTES_IO]
    lea ecx, [ebp + CHAR_TMP]
    push 0
    push eax
    push 1
    push ecx
    push dword [ebp + H_STDIN]
    call [iat_ReadFile]
    test eax, eax
    jz .hit_eof
    cmp dword [ebp + BYTES_IO], 0
    je .hit_eof

    mov al, [ebp + CHAR_TMP]
    cmp al, 13                  ; ignore '\r'
    je .read_ch
    cmp al, 10                  ; stop on '\n'
    je .line_done
    cmp ebx, 126
    jae .read_ch                ; cap stored chars, drain remainder of line
    mov [ebp + INBUF + ebx], al
    inc ebx
    jmp .read_ch

.hit_eof:
    mov byte [ebp + EOF_FLAG], 1

.line_done:
    mov byte [ebp + INBUF + ebx], 0
    test ebx, ebx
    jnz .have_line
    cmp byte [ebp + EOF_FLAG], 0
    jne .exit_zero
    jmp .repl_loop

.have_line:
    lea esi, [ebp + INBUF]
.trim_repl:
    mov al, [esi]
    cmp al, ' '
    je .adv_trim
    cmp al, 9
    jne .chk_empty
.adv_trim:
    inc esi
    jmp .trim_repl

.chk_empty:
    cmp byte [esi], 0
    je .after_eval

    ; Quit on 'q' or 'Q' followed by NUL/space/tab
    mov al, [esi]
    or al, 0x20
    cmp al, 'q'
    jne .do_eval
    mov al, [esi + 1]
    test al, al
    jz .exit_zero
    cmp al, ' '
    je .exit_zero
    cmp al, 9
    je .exit_zero

.do_eval:
    call eval_and_print

.after_eval:
    cmp byte [ebp + EOF_FLAG], 0
    je .repl_loop

.exit_zero:
    push 0
    call [iat_ExitProcess]

; ----------------------------------------------------------------------------
; eval_and_print: evaluates expression at ESI, writes result/error to stdout
; Returns: EAX = 0 on success, 1 on error
; ----------------------------------------------------------------------------
eval_and_print:
    fninit

    call skip_ws
    call parse_num
    jc .err_syntax

    call skip_ws
    mov bl, [esi]
    cmp bl, '+'
    je .op_ok
    cmp bl, '-'
    je .op_ok
    cmp bl, '*'
    je .op_ok
    cmp bl, '/'
    jne .err_syntax
.op_ok:
    mov [ebp + OP_CHAR], bl
    inc esi

    call skip_ws
    call parse_num
    jc .err_syntax

    call skip_ws
    cmp byte [esi], 0
    jne .err_syntax

    mov bl, [ebp + OP_CHAR]
    cmp bl, '+'
    je .do_add
    cmp bl, '-'
    je .do_sub
    cmp bl, '*'
    je .do_mul

    ; Division: check divisor != 0
    ftst
    fnstsw ax
    sahf
    jp .err_syntax
    jz .err_div0
    fdivp st1, st0
    jmp .format_result

.do_add:
    faddp st1, st0
    jmp .format_result

.do_sub:
    fsubp st1, st0
    jmp .format_result

.do_mul:
    fmulp st1, st0

.format_result:
    mov byte [ebp + IS_NEG], 0
    ftst
    fnstsw ax
    sahf
    jp .err_syntax
    jnc .not_neg
    mov byte [ebp + IS_NEG], 1
    fchs

.not_neg:
    fmul dword [flt_1e6]
    fistp qword [ebp + QTMP]
    mov eax, [ebp + QTMP]
    mov edx, [ebp + QTMP + 4]
    test edx, edx
    js .err_syntax              ; overflow / integer indefinite

    ; Avoid printing "-0"
    mov ecx, eax
    or ecx, edx
    jnz .build_digits
    mov byte [ebp + IS_NEG], 0

.build_digits:
    lea edi, [ebp + OUTBUF_END - 2]
    mov byte [edi], 13          ; '\r'
    mov byte [edi + 1], 10      ; '\n'

    xor bh, bh                  ; bh = 1 once any non-zero frac digit emitted
    mov esi, 6

.frac_loop_out:
    call div64_by_10            ; remainder in ECX
    test bh, bh
    jnz .emit_frac
    test ecx, ecx
    jz .skip_frac
    mov bh, 1
.emit_frac:
    add cl, '0'
    dec edi
    mov [edi], cl
.skip_frac:
    dec esi
    jnz .frac_loop_out

    test bh, bh
    jz .int_loop_out
    dec edi
    mov byte [edi], '.'

.int_loop_out:
    call div64_by_10
    add cl, '0'
    dec edi
    mov [edi], cl
    mov ecx, eax
    or ecx, edx
    jnz .int_loop_out

    cmp byte [ebp + IS_NEG], 0
    je .write_out
    dec edi
    mov byte [edi], '-'

.write_out:
    lea ecx, [ebp + OUTBUF_END]
    sub ecx, edi
    push ecx
    push edi
    call write_stdout
    xor eax, eax
    ret

.err_div0:
    push str_div0_len
    push str_div0
    call write_stdout
    mov eax, 1
    ret

.err_syntax:
    push str_err_len
    push str_err
    call write_stdout
    mov eax, 1
    ret

; ----------------------------------------------------------------------------
; skip_ws: advance ESI past spaces, tabs, and double-quotes
; ----------------------------------------------------------------------------
skip_ws:
    mov al, [esi]
    cmp al, ' '
    je .next
    cmp al, 9
    je .next
    cmp al, '"'
    je .next
    ret
.next:
    inc esi
    jmp skip_ws

; ----------------------------------------------------------------------------
; parse_num: parses signed decimal at ESI onto ST(0)
; Output: CF = 0 on success (ST(0) pushed), CF = 1 on failure (nothing pushed)
; ----------------------------------------------------------------------------
parse_num:
    xor ebx, ebx                ; bl = sign flag
    mov al, [esi]
    cmp al, '-'
    jne .chk_plus
    mov bl, 1
    inc esi
    jmp .sign_done
.chk_plus:
    cmp al, '+'
    jne .sign_done
    inc esi
.sign_done:
    fldz                        ; ST(0) = mantissa
    xor ecx, ecx                ; digit count

.int_loop:
    movzx eax, byte [esi]
    sub al, '0'
    cmp al, 9
    ja .chk_dot
    inc ecx
    inc esi
    fmul dword [flt_10]
    mov [ebp + DIGIT_INT], eax
    fiadd dword [ebp + DIGIT_INT]
    jmp .int_loop

.chk_dot:
    cmp byte [esi], '.'
    jne .digits_done
    inc esi
    fld1                        ; ST(0) = scale (1.0), ST(1) = mantissa

.frac_loop:
    movzx eax, byte [esi]
    sub al, '0'
    cmp al, 9
    ja .frac_done
    inc ecx
    inc esi
    fmul dword [flt_10]         ; scale *= 10
    fxch
    fmul dword [flt_10]         ; mantissa *= 10
    mov [ebp + DIGIT_INT], eax
    fiadd dword [ebp + DIGIT_INT]
    fxch
    jmp .frac_loop

.frac_done:
    fdivp st1, st0              ; ST(0) = mantissa / scale

.digits_done:
    test ecx, ecx
    jz .fail
    test bl, bl
    jz .ok
    fchs
.ok:
    clc
    ret
.fail:
    fstp st0
    stc
    ret

; ----------------------------------------------------------------------------
; div64_by_10: divides unsigned 64-bit EDX:EAX by 10
; Output: EDX:EAX = quotient, ECX = remainder (0..9)
; ----------------------------------------------------------------------------
div64_by_10:
    push ebx
    mov ebx, 10
    mov ecx, eax
    mov eax, edx
    xor edx, edx
    div ebx
    xchg eax, ecx
    div ebx
    xchg edx, ecx
    pop ebx
    ret

; ----------------------------------------------------------------------------
; write_stdout(ptr, len): stdcall helper
; ----------------------------------------------------------------------------
write_stdout:
    lea eax, [ebp + BYTES_IO]
    push 0
    push eax
    push dword [esp + 16]       ; len
    push dword [esp + 16]       ; ptr
    push dword [ebp + H_STDOUT]
    call [iat_WriteFile]
    ret 8

text_end:
    times ((0x200 - (($ - $$) & 0x1FF)) & 0x1FF) db 0

; ============================================================================
; .rdata Section — Imports, Constants, Strings
; ============================================================================
section .rdata follows=.text align=0x200 vstart=(IMAGE_BASE + 0x2000)

rdata_start:

import_dir:
    dd ilt_kernel32 - IMAGE_BASE
    dd 0
    dd 0
    dd dll_kernel32 - IMAGE_BASE
    dd iat_kernel32 - IMAGE_BASE
    times 5 dd 0
import_dir_end:

ilt_kernel32:
    dd imp_GetStdHandle - IMAGE_BASE
    dd imp_ReadFile - IMAGE_BASE
    dd imp_WriteFile - IMAGE_BASE
    dd imp_GetCommandLineA - IMAGE_BASE
    dd imp_GetFileType - IMAGE_BASE
    dd imp_ExitProcess - IMAGE_BASE
    dd 0

iat_kernel32:
iat_GetStdHandle:       dd imp_GetStdHandle - IMAGE_BASE
iat_ReadFile:           dd imp_ReadFile - IMAGE_BASE
iat_WriteFile:          dd imp_WriteFile - IMAGE_BASE
iat_GetCommandLineA:    dd imp_GetCommandLineA - IMAGE_BASE
iat_GetFileType:        dd imp_GetFileType - IMAGE_BASE
iat_ExitProcess:        dd imp_ExitProcess - IMAGE_BASE
                        dd 0
iat_kernel32_end:

dll_kernel32:       db 'kernel32.dll', 0

align 2, db 0
imp_GetStdHandle:   dw 0
                    db 'GetStdHandle', 0
align 2, db 0
imp_ReadFile:       dw 0
                    db 'ReadFile', 0
align 2, db 0
imp_WriteFile:      dw 0
                    db 'WriteFile', 0
align 2, db 0
imp_GetCommandLineA: dw 0
                    db 'GetCommandLineA', 0
align 2, db 0
imp_GetFileType:    dw 0
                    db 'GetFileType', 0
align 2, db 0
imp_ExitProcess:    dw 0
                    db 'ExitProcess', 0

align 4, db 0
flt_10:             dd 10.0
flt_1e6:            dd 1000000.0

str_prompt:         db '> '
str_err:            db 'ERR', 13, 10
str_err_len         equ $ - str_err
str_div0:           db 'ERR: div/0', 13, 10
str_div0_len        equ $ - str_div0

rdata_end:
    times ((0x200 - (($ - $$) & 0x1FF)) & 0x1FF) db 0
