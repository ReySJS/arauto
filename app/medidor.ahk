#Requires AutoHotkey v2.0 64-bit

; medidor: descobre se o Claude está falando ou ouvindo só pelos medidores de volume do Windows
; (os mesmos números das barrinhas do Mixer de Volume). Não abre o microfone e não grava som.
; Usado pelo holograma e pelo auxiliar.ahk, que só liga a voz se não houver chamada.

; ============================== CONFIGURAÇÃO ==============================

; De quem é a voz
global ClaudeProcess  := "claude.exe"    ; programa cujo som conta como fala do Claude, em qualquer saída
global FallbackOutput := "CABLE Input"   ; em chamada, se o som do programa não for achado, mede esta saída ("" desliga)

; Volumes de 0 a 1 (veja os valores ao vivo em Medidores de som)
global OutMin      := 0.01    ; volume mínimo para contar como fala do Claude
global MicMin      := 0.02    ; volume mínimo para contar como fala sua, em sala silenciosa
global MicMax      := 0.15    ; o mínimo sobe sozinho com o ruído da sala, até este limite
global NoiseFactor := 3       ; quantas vezes acima do ruído a voz precisa estar
global LoudPeak    := 0.5     ; volume que já conta como o máximo no desenho

; Tempos em milissegundos
global StartMs       := 120     ; som mais curto que isto é ignorado
global GapMs         := 150     ; buraco entre sílabas que não interrompe a contagem acima
global SpeakHoldMs   := 800     ; pausa do Claude que ainda conta como falando
global ListenHoldMs  := 1100    ; pausa sua que ainda conta como ouvindo
global MinSpeechMs   := 350     ; fala sua mais curta que isto não vira "pensando"
global ThinkMaxMs    := 20000   ; depois disto sem resposta, volta ao repouso
global NoiseWindowMs := 4000    ; janela usada para medir o ruído da sala

; ============================== ESTADO ==============================

; Pure logic, no Windows calls: receives the time and the two volumes, decides state and level.
class VoiceState {
    state := "idle"
    level := 0.0
    Hearing => this.outSince || this.micSince   ; some sound now, even if still too short to count
    micThreshold := MicMin
    lastTime := 0
    outSince := 0, lastOut := 0          ; Claude's voice
    micSince := 0, lastMic := 0          ; user's voice
    voiced := 0                          ; ms of user's voice in the current turn
    thinkingSince := 0
    smooth := 0.0, quietNow := 1.0, quietBefore := 1.0, quietStart := 0   ; background noise

    ; now in ms; out and mic are peaks from 0 to 1
    Update(now, inCall, out, mic) {
        step := this.lastTime ? Min(now - this.lastTime, 250) : 0
        this.lastTime := now

        ; Claude's voice wins: what comes out of the speakers also reaches the microphone.
        if out >= OutMin {
            this.outSince := this.outSince || now
            this.lastOut := now
            if now - this.outSince >= StartMs
                this.state := "speaking"
        } else if now - this.lastOut > GapMs
            this.outSince := 0
        if this.state = "speaking" {
            if now - this.lastOut <= SpeakHoldMs {
                this.ForgetUser()
                return this.level := VoiceState.Scale(out, OutMin)
            }
            this.state := "idle"
        }

        if !inCall {
            this.ForgetUser(), this.state := "idle", this.ResetNoise()
            return this.level := 0
        }

        this.FollowNoise(now, step, mic)
        if mic >= this.micThreshold {
            this.micSince := this.micSince || now
            this.lastMic := now, this.voiced += step
            if now - this.micSince >= StartMs
                this.state := "listening"
        } else if now - this.lastMic > GapMs
            this.micSince := 0

        if this.state = "listening" {
            if now - this.lastMic > ListenHoldMs {
                this.state := this.voiced >= MinSpeechMs ? "thinking" : "idle"
                this.thinkingSince := now, this.voiced := 0
            }
        } else if !this.micSince
            this.voiced := 0
        if this.state = "thinking" && now - this.thinkingSince > ThinkMaxMs
            this.state := "idle"
        return this.level := this.state = "listening" ? VoiceState.Scale(mic, this.micThreshold) : 0
    }

    ForgetUser() {
        this.micSince := this.lastMic := this.voiced := 0
    }

    ResetNoise() {
        this.smooth := 0.0, this.quietNow := this.quietBefore := 1.0, this.quietStart := 0
        this.micThreshold := MicMin
    }

    ; The quietest moment of the last seconds is the room's noise; a voice must be well above it.
    FollowNoise(now, step, mic) {
        this.smooth += (mic - this.smooth) * (1 - Exp(-step / 120))
        if !this.quietStart
            this.quietStart := now, this.smooth := mic
        if now - this.quietStart > NoiseWindowMs
            this.quietBefore := this.quietNow, this.quietNow := 1.0, this.quietStart := now
        this.quietNow := Min(this.quietNow, this.smooth)
        this.micThreshold := Max(MicMin, Min(MicMax, Min(this.quietNow, this.quietBefore) * NoiseFactor))
    }

    ; Ears hear in dB: from the threshold to LoudPeak becomes 0 to 1.
    static Scale(peak, threshold) {
        if peak < threshold
            return 0.0
        return Min(1.0, 0.15 + 0.85 * Ln(peak / threshold) / Ln(LoudPeak / threshold))
    }
}

; ============================== MEDIDORES ==============================
; Method numbers are the positions in mmdeviceapi.h, audiopolicy.h, endpointvolume.h and propsys.h.
; Every interface is wrapped in ComValue, which releases it when the last reference goes away.

class VoiceMeters {
    outputs := []        ; {meter, device}: Claude's playback, on any output
    microphones := []    ; {meter, device}: microphones Claude is using now
    others := []         ; names of other programs using a microphone (for the diagnostics)
    usingFallback := false
    lastError := ""
    scanMs := 0
    enumerator := 0

    InCall => this.microphones.Length > 0

    ; Looks for Claude's audio again. Runs every second or two, so devices and the app may come and go.
    Scan() {
        start := A_TickCount
        outputs := [], microphones := [], others := [], this.lastError := "", fallback := 0, playing := 0
        try {
            if !this.enumerator
                this.enumerator := ComObject("{BCDE0395-E52F-467C-8E3D-C4579291692E}", "{A95664D2-9614-4F35-A746-DE8DB63617E6}")
            for flow in [0, 1] {   ; playback, capture
                ComCall(3, this.enumerator, "int", flow, "uint", 1, "ptr*", &p := 0)   ; EnumAudioEndpoints, active only
                devices := ComValue(13, p)
                ComCall(3, devices, "uint*", &count := 0)
                loop count {
                    try {
                        ComCall(4, devices, "uint", A_Index - 1, "ptr*", &p := 0)      ; Item
                        device := ComValue(13, p), name := this.DeviceName(device)
                        meters := this.ClaudeSessions(device, others, flow, &active)
                        if flow = 0 {
                            playing += active
                            for meter in meters
                                outputs.Push({meter: meter, device: name})
                            if FallbackOutput != "" && !fallback && InStr(name, FallbackOutput)
                                fallback := {meter: this.DeviceMeter(device), device: name}
                        } else if active
                            microphones.Push({meter: this.DeviceMeter(device), device: name})
                    } catch as err   ; one device may vanish in the middle; the others still count
                        this.lastError := err.Message
                }
            }
        } catch as err {
            this.lastError := err.Message, this.enumerator := 0   ; Windows audio service restarted
        }
        this.usingFallback := false
        if !playing && microphones.Length && fallback
            outputs.Push(fallback), this.usingFallback := true
        this.outputs := outputs, this.microphones := microphones, this.others := others
        this.scanMs := A_TickCount - start
    }

    ; Highest peak among the meters. A meter that fails (device removed) is dropped until the next scan.
    Peak(list) {
        top := 0.0, i := list.Length
        while i {
            try {
                ComCall(3, list[i].meter, "float*", &value := 0.0)   ; GetPeakValue
                top := Max(top, value)
            } catch as err {
                this.lastError := err.Message
                list.RemoveAt(i)
            }
            i--
        }
        return top
    }

    ClaudeSessions(device, others, flow, &active) {
        found := [], active := 0
        manager := this.Activate(device, "{77AA99A0-1BD6-484F-8BC7-2C654C9A9B6F}")   ; IAudioSessionManager2
        ComCall(5, manager, "ptr*", &p := 0)                   ; GetSessionEnumerator
        sessions := ComValue(13, p)
        ComCall(3, sessions, "int*", &count := 0)
        loop count {
            ComCall(4, sessions, "int", A_Index - 1, "ptr*", &p := 0)   ; GetSession
            session := ComValue(13, p)
            ComCall(3, session, "int*", &state := 0)           ; GetState: 0 stopped, 1 active, 2 expired
            if state = 2 || (flow = 1 && state = 0)
                continue
            session2 := ComObjQuery(session, "{BFB7FF88-7239-4FC9-8FA2-07C950BE9C6D}")
            ComCall(14, session2, "uint*", &pid := 0)          ; GetProcessId
            process := ""
            try process := pid ? ProcessGetName(pid) : ""
            if process = ClaudeProcess {
                active += state = 1
                found.Push(ComObjQuery(session, "{C02216F6-8C67-4B5B-9D00-D008E73E0064}"))
            }
            else if flow = 1
                others.Push(process = "" ? T("som_processo", pid) : process)
        }
        return found
    }

    DeviceMeter(device) => this.Activate(device, "{C02216F6-8C67-4B5B-9D00-D008E73E0064}")

    Activate(device, iid) {
        guid := Buffer(16)
        DllCall("ole32\CLSIDFromString", "str", iid, "ptr", guid, "hresult")
        ComCall(3, device, "ptr", guid, "uint", 23, "ptr", 0, "ptr*", &p := 0)
        return ComValue(13, p)
    }

    DeviceName(device) {
        name := T("som_sem_nome")
        try {
            ComCall(4, device, "uint", 0, "ptr*", &p := 0)     ; OpenPropertyStore, read only
            store := ComValue(13, p)
            key := Buffer(20), value := Buffer(24, 0)          ; PKEY_Device_FriendlyName
            DllCall("ole32\CLSIDFromString", "str", "{A45C254E-DF1C-4EFD-8020-67D146A850E0}", "ptr", key, "hresult")
            NumPut("uint", 14, key, 16)
            ComCall(5, store, "ptr", key, "ptr", value)        ; GetValue
            if NumGet(value, 0, "ushort") = 31                 ; VT_LPWSTR
                name := StrGet(NumGet(value, 8, "ptr"))
            DllCall("ole32\PropVariantClear", "ptr", value)
        }
        return name
    }
}
