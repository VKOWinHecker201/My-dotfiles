import QtQuick
import Quickshell
import Quickshell.Services.Pam

Scope {
    id: ctx

    signal unlocked()
    signal authFailed()

    property bool promptVisible: false
    property string currentText: ""
    property bool unlockInProgress: false
    property bool showFailure: false
    property string statusMessage: ""

    function reset() {
        promptVisible = false
        currentText = ""
        unlockInProgress = false
        showFailure = false
        statusMessage = ""
        if (pam.active) pam.abort()
    }

    function openPrompt(initialChar) {
        if (!promptVisible) {
            promptVisible = true
            showFailure = false
            statusMessage = ""
        }
        if (initialChar && initialChar.length > 0) {
            currentText += initialChar
        }
    }

    function tryUnlock() {
        if (unlockInProgress || currentText.length === 0) return
        unlockInProgress = true
        showFailure = false
        statusMessage = ""

        if (!pam.start()) {
            unlockInProgress = false
            showFailure = true
            statusMessage = "Unable to start PAM authentication"
            ctx.authFailed()
        }
    }

    PamContext {
        id: pam
        configDirectory: "pam"
        config: "password.conf"

        onPamMessage: {
            if (this.responseRequired) {
                this.respond(ctx.currentText)
            }
        }

        onCompleted: (result) => {
            ctx.unlockInProgress = false
            if (result === PamResult.Success) {
                ctx.currentText = ""
                ctx.showFailure = false
                ctx.statusMessage = ""
                ctx.unlocked()
            } else {
                ctx.currentText = ""
                ctx.showFailure = true
                ctx.statusMessage = "The password is incorrect. Try again."
                ctx.authFailed()
            }
        }

        onError: (err) => {
            ctx.unlockInProgress = false
            ctx.showFailure = true
            ctx.statusMessage = "Authentication error (" + PamError.toString(err) + ")"
            ctx.authFailed()
        }
    }
}
