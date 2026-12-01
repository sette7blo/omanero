import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "qml"
import "Model.js" as Model

Panel {
  id: root
  moduleName: "io.github.sette7blo.omanero"
  ipcTarget: "io.github.sette7blo.omanero"
  manageIpc: false

  property var anchorItem: null
  property var hostWidget: null
  property var service: null
  property bool showSettings: false
  property string tab: "send"
  property string setupMode: "create"
  property string formError: ""
  property bool copied: false
  property bool copiedLink: false
  property bool copiedTx: false
  // The label field for a new subaddress, folded away until asked for.
  property bool addingAddress: false
  // 0 is the main address, otherwise the subaddress index shown on Receive.
  property int receiveIndex: 0
  property var pickedTip: null
  // Adding another wallet next to the ones that exist.
  property bool addingWallet: false
  property bool confirmRemove: false
  // The short wallet list under the header, opened from its button or with W.
  property bool pickingWallet: false
  readonly property bool canPickWallet: st.walletExists && st.wallets.length > 1
    && (view === "wallet" || view === "locked")
  property string appliedRequest: ""

  // Settings draft, filled when the settings view opens.
  property string draftNetwork: "mainnet"

  readonly property var barIdentity: hostWidget || root

  readonly property color foreground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color accent: Commons.Color.accent
  readonly property color dim: Qt.darker(foreground, 1.55)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  readonly property var st: service ? service.status : Model.emptyStatus()
  readonly property bool busy: service ? service.busy === true : false
  readonly property var request: st.request
  readonly property string requestId: request ? request.id : ""
  readonly property var seedInfo: service ? service.seedInfo : null
  readonly property var review: service ? service.review : null
  readonly property var receipt: service ? service.receipt : null
  // Only a code for the address on screen is drawn; one left over from another
  // network or wallet is not.
  readonly property var receivePick: receiveIndex > 0 ? Model.subaddressAt(st.subaddresses, receiveIndex) : null
  readonly property string receiveAddress: receivePick ? receivePick.address : st.address
  readonly property string walletKey: st.network + "/" + st.wallet
  // "" for no amount, null while the typed amount is not valid.
  readonly property var askedAmount: Model.qrAmount(qrAmountField.text)
  readonly property string receiveLink: askedAmount === null ? "" : Model.paymentLink(receiveAddress, askedAmount)
  // The last code for the picked address. While a new amount is being drawn it
  // stays on screen, dimmed, so the card does not jump; it is never shown for
  // an amount that is not valid.
  readonly property var qr: service && service.qr && service.qr.address === receiveAddress
    && askedAmount !== null ? service.qr : null
  readonly property bool qrCurrent: qr !== null && qr.amount === askedAmount

  // loading | missing | seed | settings | setup | locked | wallet
  readonly property string view: {
    if (!service || !service.loaded) return "loading"
    if (!st.installed) return "missing"
    if (seedInfo) return "seed"
    if (showSettings) return "settings"
    if (!st.walletExists || addingWallet) return "setup"
    if (!st.unlocked) return "locked"
    return "wallet"
  }

  readonly property bool typing: seedField.activeFocus || heightField.activeFocus
    || newPassField.activeFocus || repeatPassField.activeFocus || unlockField.activeFocus
    || addressField.activeFocus || amountField.activeFocus || nodeField.activeFocus
    || lockField.field.activeFocus || nameField.activeFocus || labelField.activeFocus
    || qrAmountField.activeFocus || receivePicker.popupOpen

  // 0 to 3, stepped by a timer while a command runs.
  property int busyStep: 0
  readonly property string busyDots: "...".slice(0, busyStep) + "   ".slice(busyStep)
  readonly property string busyLine: busyText !== "" ? busyText + (Style.reduceMotion ? "..." : busyDots) : ""
  readonly property bool settingUp: busy && service !== null
    && (service.busyKind === "create" || service.busyKind === "restore")

  readonly property string busyText: {
    if (!busy || !service) return ""
    var kind = service.busyKind
    if (kind === "create") return "Creating the wallet"
    if (kind === "restore") return "Restoring the wallet"
    if (kind === "unlock") return "Opening the wallet"
    if (kind === "lock") return "Saving and locking"
    if (kind === "preview") return "Building the transaction"
    if (kind === "relay") return "Sending"
    if (kind === "config") return "Saving"
    if (kind === "forget") return "Removing the wallet"
    if (kind === "address") return "Making a new address"
    return ""
  }

  readonly property string errorText: formError !== "" ? formError : (service ? service.error : "")

  // The code is drawn whenever the Receive tab is on screen.
  readonly property bool showQr: root.opened && root.view === "wallet" && root.tab === "receive"
  readonly property var balance: Model.balanceParts(st.balance)
  readonly property string pending: Model.pendingAmount(st)
  readonly property string tone: Model.syncTone(st)
  readonly property var receiveOptions: [{ value: "0", label: "Main address" }].concat(
    (st.subaddresses || []).map(function(item) { return { value: String(item.index), label: Model.subaddressName(item) } }))

  readonly property var historyRows: Model.transferRows(service ? service.transfers : [], Date.now(), st.subaddresses)

  function pickReceive(index) {
    root.receiveIndex = index
    root.copied = false
    root.copiedLink = false
  }

  function loadQrIfShown() {
    if (!root.showQr || root.receiveAddress === "" || root.askedAmount === null || !root.service) return
    // Compared here rather than through qrCurrent, which can still hold the
    // old answer while a change handler runs.
    var drawn = root.service.qr
    if (drawn && drawn.address === root.receiveAddress && drawn.amount === root.askedAmount) return
    root.service.loadQr(root.receiveAddress, root.askedAmount)
  }

  function makeAddress() {
    if (root.busy || !root.service) return
    clearMessages()
    root.service.newAddress(labelField.text.trim())
  }

  onReceiveAddressChanged: loadQrIfShown()
  onShowQrChanged: loadQrIfShown()
  // Here rather than in the field's onTextChanged: that handler can run before
  // askedAmount has caught up with the new text.
  onAskedAmountChanged: {
    root.copiedLink = false
    loadQrIfShown()
  }
  // Another wallet has its own subaddresses; start again from its main address.
  onWalletKeyChanged: root.receiveIndex = 0

  function clearMessages() {
    root.formError = ""
    if (root.service) root.service.clearError()
  }

  function clearSecrets() {
    seedField.text = ""
    newPassField.text = ""
    repeatPassField.text = ""
    unlockField.text = ""
  }

  function submitSetup() {
    if (root.busy || !root.service) return
    clearMessages()
    var problem = Model.passwordProblem(newPassField.text, repeatPassField.text)
    if (root.setupMode === "restore") {
      problem = Model.seedProblem(seedField.text) || (heightField.text.trim() === ""
        ? "Enter the restore height: a block number or a date." : "") || problem
    }
    var name = root.addingWallet ? nameField.text.trim().toLowerCase() : ""
    if (root.addingWallet) problem = Model.walletNameProblem(name, root.st.wallets) || problem
    if (problem !== "") { root.formError = problem; return }
    if (root.setupMode === "restore") root.service.restore(seedField.text, newPassField.text, heightField.text, name)
    else root.service.create(newPassField.text, name)
  }

  function startAddWallet() {
    clearMessages()
    clearSecrets()
    nameField.text = ""
    root.setupMode = "create"
    root.showSettings = false
    root.addingWallet = true
  }

  function switchWallet(name) {
    root.pickingWallet = false
    if (root.busy || !root.service || name === root.st.wallet) return
    clearMessages()
    root.resetSend()
    root.service.saveConfig({ wallet: name })
  }

  function stepTab(direction) {
    if (root.view === "wallet" && !root.review) root.tab = Model.nextTab(root.tab, direction)
  }

  // 1 to 4 pick a tab, W opens the wallet list, L (with Shift) locks. Plain l
  // belongs to the shell's h/l movement, which steps through the tabs.
  function handleKey(text) {
    var tab = Model.tabForKey(text)
    if (tab !== "" && root.view === "wallet" && !root.review) { root.tab = tab; return }
    if ((text === "w" || text === "W") && root.canPickWallet) { root.pickingWallet = !root.pickingWallet; return }
    if (text === "L" && root.view === "wallet" && root.service && !root.busy) root.service.lock()
  }

  function submitUnlock() {
    if (root.busy || !root.service) return
    clearMessages()
    if (unlockField.text === "") { root.formError = "Enter the wallet password."; return }
    root.service.unlock(unlockField.text)
  }

  function submitReview() {
    if (root.busy || !root.service) return
    clearMessages()
    var problem = Model.sendProblem(addressField.text, amountField.text, root.st.network)
    if (problem !== "") { root.formError = problem; return }
    root.service.previewSend(addressField.text.replace(/\s+/g, ""), amountField.text.replace(/\s+/g, ""))
  }

  function pickTip(item) {
    clearMessages()
    root.pickedTip = item
    addressField.text = item.address
    amountField.forceActiveFocus()
  }

  function resetSend() {
    root.pickedTip = null
    addressField.text = ""
    amountField.text = ""
    if (root.service) {
      root.service.cancelReview()
      root.service.clearReceipt()
    }
  }

  function applyRequest() {
    if (root.requestId === "" || root.requestId === root.appliedRequest) return
    root.appliedRequest = root.requestId
    root.pickedTip = null
    root.showSettings = false
    root.tab = "send"
    clearMessages()
    if (root.service) {
      root.service.cancelReview()
      root.service.clearReceipt()
    }
    addressField.text = root.request.address
    amountField.text = root.request.amount
  }

  function openSettings() {
    root.draftNetwork = root.st.network
    nodeField.text = root.st.customNode
    lockField.value = root.st.autoLockMinutes
    clearMessages()
    root.confirmRemove = false
    root.showSettings = true
  }

  function saveSettings() {
    if (root.busy || !root.service) return
    clearMessages()
    var changes = { autoLockMinutes: lockField.value }
    if (root.draftNetwork !== root.st.network) changes.network = root.draftNetwork
    else changes.node = nodeField.text.trim()
    root.service.saveConfig(changes)
  }

  // Read again each time the tab is shown: a plugin may have been installed
  // or removed since.
  function loadPluginsIfShown() {
    if (root.opened && root.view === "wallet" && root.tab === "plugins" && root.service) root.service.loadPlugins()
  }

  function pickPlugin(item) {
    root.tab = "send"
    pickTip(item)
  }

  function loadHistoryIfShown() {
    if (root.opened && root.view === "wallet" && root.tab === "history"
        && root.service && !root.service.transfersLoaded) root.service.loadHistory()
  }

  onRequestIdChanged: applyRequest()
  onTabChanged: { clearMessages(); loadHistoryIfShown(); loadPluginsIfShown() }
  onViewChanged: { root.formError = ""; loadHistoryIfShown() }
  onSetupModeChanged: clearMessages()

  Connections {
    target: root
    function onOpenedChanged() {
      if (root.service) root.service.panelOpen = root.opened
      if (!root.opened) {
        // No text field keeps focus, so none is editable while hidden; see
        // GuardedTextField.
        keyCatcher.forceActiveFocus()
        root.showSettings = false
        root.copied = false
        root.addingAddress = false
        root.copiedTx = false
        labelField.text = ""
        qrAmountField.text = ""
        root.addingWallet = false
        root.confirmRemove = false
        root.pickingWallet = false
        root.clearSecrets()
      } else {
        root.applyRequest()
        root.loadHistoryIfShown()
      }
    }
  }

  Connections {
    target: root.service
    ignoreUnknownSignals: true
    function onFinished(kind, ok) {
      // A password or seed stays in a field only until the command it was
      // typed for has run.
      if (kind === "create" || kind === "restore" || kind === "unlock") root.clearSecrets()
      if (kind === "restore" && ok) heightField.text = ""
      if ((kind === "create" || kind === "restore") && ok) root.addingWallet = false
      if (kind === "forget") { root.confirmRemove = false; if (ok) root.showSettings = false }
      if (kind === "relay" && ok) { addressField.text = ""; amountField.text = ""; root.pickedTip = null }
      if (kind === "config" && ok) root.showSettings = false
      if (kind === "lock") qrAmountField.text = ""
      if (kind === "address" && ok) {
        labelField.text = ""
        root.addingAddress = false
        // The field folds away; it must not keep focus, see GuardedTextField.
        if (labelField.activeFocus) keyCatcher.forceActiveFocus()
        root.pickReceive(root.service.madeIndex)
      }
      // A code asked for while another address was picked draws nothing; ask again.
      if (kind === "qr" && ok) root.loadQrIfShown()
      if (kind === "dismiss") root.resetSend()
      root.loadHistoryIfShown()
    }
  }

  Timer {
    interval: 400
    repeat: true
    running: root.busy && root.opened && !Style.reduceMotion
    onRunningChanged: root.busyStep = 0
    onTriggered: root.busyStep = (root.busyStep + 1) % 4
  }

  Timer {
    interval: 2000
    running: root.copied
    onTriggered: root.copied = false
  }

  Timer {
    interval: 2000
    running: root.copiedTx
    onTriggered: root.copiedTx = false
  }


  // ---- Building blocks -----------------------------------------------------

  component FieldLabel: Text {
    textFormat: Text.PlainText
    color: root.dim
    font.family: root.fontFamily
    font.pixelSize: Style.font.bodySmall
  }

  component Body: Text {
    textFormat: Text.PlainText
    width: parent ? parent.width : implicitWidth
    color: root.foreground
    wrapMode: Text.WordWrap
    lineHeight: 1.15
    font.family: root.fontFamily
    font.pixelSize: Style.font.body
  }

  component Note: Text {
    textFormat: Text.PlainText
    width: parent ? parent.width : implicitWidth
    color: root.dim
    wrapMode: Text.WordWrap
    lineHeight: 1.15
    font.family: root.fontFamily
    font.pixelSize: Style.font.caption
  }

  component Field: Column {
    property alias label: fieldLabel.text
    default property alias content: fieldBody.data
    width: parent ? parent.width : implicitWidth
    spacing: Style.spacing.md
    FieldLabel { id: fieldLabel }
    Column {
      id: fieldBody
      width: parent.width
      spacing: Style.spacing.md
    }
  }

  // Secondary actions: outlined, never louder than the one primary action.
  component PanelButton: Button {
    bordered: true
    enabled: !root.busy
    opacity: enabled ? 1 : 0.45
    foreground: root.foreground
    accent: root.accent
    fontFamily: root.fontFamily
  }

  // Small text-only actions such as Clear.
  component LinkButton: Button {
    enabled: !root.busy
    opacity: enabled ? 1 : 0.45
    foreground: root.dim
    accent: root.accent
    fontFamily: root.fontFamily
    fontSize: Style.font.bodySmall
    horizontalPadding: Style.spacing.md
    verticalPadding: Style.spacing.xxs
  }

  // The one thing each screen is for, filled with the theme accent. Drawn here
  // rather than with Button, whose hover fill replaces the background.
  component PrimaryButton: Rectangle {
    id: primary
    property string text: ""
    signal clicked()

    enabled: !root.busy
    implicitWidth: primaryLabel.implicitWidth + Style.spacing.controlPaddingX * 4
    implicitHeight: primaryLabel.implicitHeight + Style.spacing.controlPaddingY * 2 + Style.spacing.sm
    radius: Style.cornerRadius
    color: !enabled ? Util.alpha(root.accent, 0.4)
      : primaryMouse.pressed ? Qt.darker(root.accent, 1.2)
      : primaryMouse.containsMouse ? Qt.lighter(root.accent, 1.12)
      : root.accent
    scale: primaryMouse.pressed ? 0.98 : 1
    Behavior on color { ColorAnimation { duration: Style.duration(120) } }
    Behavior on scale { NumberAnimation { duration: Style.duration(140) } }

    Text {
      id: primaryLabel
      textFormat: Text.PlainText
      anchors.centerIn: parent
      width: Math.min(implicitWidth, primary.width - Style.spacing.controlPaddingX * 2)
      elide: Text.ElideRight
      text: primary.text
      color: Commons.Color.background
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
      font.bold: true
    }

    MouseArea {
      id: primaryMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: if (primary.enabled) primary.clicked()
    }
  }

  // A name on the left, its value on the right, for review and receipt lines.
  component KeyValue: RowLayout {
    property alias name: kvName.text
    property alias value: kvValue.text
    property bool strong: false
    width: parent ? parent.width : implicitWidth
    spacing: Style.spacing.lg
    FieldLabel { id: kvName; Layout.alignment: Qt.AlignTop }
    Item { Layout.fillWidth: true }
    Text {
      id: kvValue
      textFormat: Text.PlainText
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
      font.bold: parent.strong
      horizontalAlignment: Text.AlignRight
    }
  }

  // An address in groups of four. The first and last groups are the ones
  // people compare, so they are bright and the middle is dimmed.
  component AddressBlock: Flow {
    id: block
    property string address: ""
    property real fontSize: Style.font.body
    readonly property var groups: Model.addressGroups(address)
    width: parent ? parent.width : implicitWidth
    spacing: Math.round(fontSize * 0.6)
    LayoutMirroring.enabled: false

    Repeater {
      model: block.groups
      Text {
        required property string modelData
        required property int index
        readonly property bool end: index < 2 || index >= block.groups.length - 2
        textFormat: Text.PlainText
        text: modelData
        color: end ? root.foreground : root.dim
        font.family: root.fontFamily
        font.pixelSize: block.fontSize
        font.bold: end
      }
    }
  }

  component Hairline: Rectangle {
    width: parent ? parent.width : 0
    height: Math.max(1, Style.spacing.hairline)
    color: Util.alpha(root.foreground, 0.1)
  }

  // ---- Panel -----------------------------------------------------------------

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.barIdentity
    bar: root.bar
    open: root.opened
    contentWidth: panel.fittedContentWidth(Style.space(420))
    contentHeight: panel.fittedContentHeight(body.implicitHeight, Style.space(720))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      blocked: root.typing
      onCloseRequested: {
        if (root.pickingWallet) root.pickingWallet = false
        else root.close()
      }
      onTabRequested: function(direction) { root.stepTab(direction) }
      onMoveRequested: function(dx, dy) { if (dx !== 0) root.stepTab(dx) }
      onTextKey: function(text, modifiers) { root.handleKey(text) }
    }

    Column {
      id: body
      width: parent.width
      spacing: Style.spacing.xxxl

      // ---- Header: the balance is the first thing read ----
      Item {
        id: header
        width: parent.width
        implicitHeight: Math.max(headerText.implicitHeight, headerActions.implicitHeight)

        MoneroIcon {
          id: headerIcon
          anchors.left: parent.left
          anchors.top: parent.top
          anchors.topMargin: Style.spacing.xs
          size: Style.font.display
          iconColor: root.view === "wallet" ? root.accent : root.foreground
          strokeWidth: 1.75
        }

        Column {
          id: headerText
          anchors.left: headerIcon.right
          anchors.leftMargin: Style.spacing.xxxl
          anchors.right: headerActions.left
          anchors.rightMargin: Style.spacing.lg
          spacing: Style.spacing.sm

          Row {
            visible: root.view === "wallet"
            spacing: 0

            Text {
              id: wholeText
              textFormat: Text.PlainText
              text: root.balance.whole
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.displayLarge
              font.bold: true
            }
            Text {
              textFormat: Text.PlainText
              anchors.baseline: wholeText.baseline
              text: root.balance.fraction
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.heading
              font.bold: true
            }
            Text {
              textFormat: Text.PlainText
              anchors.baseline: wholeText.baseline
              leftPadding: Style.spacing.md
              text: "XMR"
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.title
            }
          }

          Text {
            textFormat: Text.PlainText
            visible: root.view !== "wallet"
            width: parent.width
            elide: Text.ElideRight
            text: root.view === "locked" ? "Locked"
              : root.view === "settings" ? "Settings"
              : root.view === "seed" ? "Your seed"
              : root.view === "setup" ? (root.addingWallet ? "Add a wallet" : "Set up Monero")
              : root.view === "missing" ? "Installing"
              : "Monero"
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.display
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            visible: text !== ""
            width: parent.width
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            // The node gets a line of its own rather than breaking at a dash.
            text: root.view === "locked" || root.view === "setup" || root.view === "settings"
              ? Model.networkLine(root.st).replace(" via ", "\nvia ") : ""
            color: root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
          }

          Row {
            spacing: Style.spacing.lg
            visible: root.view === "wallet"

            Rectangle {
              id: toneDot
              width: Style.space(7)
              height: width
              radius: width / 2
              anchors.verticalCenter: parent.verticalCenter
              color: root.tone === "ready" ? root.accent
                : root.tone === "offline" ? Commons.Color.urgent
                : root.dim

              SequentialAnimation on opacity {
                running: root.view === "wallet" && root.tone === "syncing" && root.opened && !Style.reduceMotion
                loops: Animation.Infinite
                onRunningChanged: if (!running) toneDot.opacity = 1
                NumberAnimation { to: 0.3; duration: 700; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
              }
            }

            Text {
              id: statusText
              textFormat: Text.PlainText
              anchors.verticalCenter: parent.verticalCenter
              text: Model.syncLine(root.st) + (Model.walletLabel(root.st) !== "" ? "   " + root.st.wallet : "")
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              elide: Text.ElideRight
              width: Math.min(implicitWidth, headerText.width - toneDot.width - parent.spacing
                - (stagenetTag.visible ? stagenetTag.width + parent.spacing : 0))
            }

            // Stagenet is play money; it is named wherever the balance is.
            Rectangle {
              id: stagenetTag
              visible: root.st.network === "stagenet" && root.view === "wallet"
              anchors.verticalCenter: parent.verticalCenter
              width: stagenetText.implicitWidth + Style.spacing.lg * 2
              height: stagenetText.implicitHeight + Style.spacing.xxs * 2
              radius: Style.cornerRadius
              color: "transparent"
              border.width: 1
              border.color: Commons.Color.urgent
              Text {
                id: stagenetText
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: "stagenet"
                color: Commons.Color.urgent
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
              }
            }
          }

          Text {
            textFormat: Text.PlainText
            visible: root.view === "wallet" && root.pending !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.pending + " XMR on the way, waiting for confirmations"
            color: root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
          }
        }

        Row {
          id: headerActions
          anchors.right: parent.right
          anchors.top: parent.top
          spacing: Style.spacing.sm

          PanelActionButton {
            visible: root.canPickWallet
            iconText: "\u{f0584}"
            tooltipText: root.pickingWallet ? "Close the wallet list" : "Switch wallet (W)"
            foreground: root.foreground
            fontFamily: root.fontFamily
            onClicked: root.pickingWallet = !root.pickingWallet
          }
          PanelActionButton {
            visible: root.view === "wallet"
            iconText: "\u{f033e}"
            tooltipText: "Lock (Shift+L)"
            foreground: root.foreground
            fontFamily: root.fontFamily
            onClicked: if (root.service && !root.busy) root.service.lock()
          }
          PanelActionButton {
            visible: root.view !== "loading" && root.view !== "missing" && root.view !== "seed"
            iconText: root.showSettings ? "\u{f0156}" : "\u{f0493}"
            tooltipText: root.showSettings ? "Close settings" : "Settings"
            foreground: root.foreground
            fontFamily: root.fontFamily
            onClicked: {
              if (root.showSettings) root.showSettings = false
              else root.openSettings()
            }
          }
        }
      }

      // ---- Wallet tools missing ----
      Column {
        width: parent.width
        spacing: Style.spacing.lg
        visible: root.view === "missing"

        Body { text: "Omanero is installing the Monero wallet tools." }
        Note { text: "A terminal opens if your password is needed. Only the wallet part is used. No blockchain is downloaded and no node runs on this computer." }
      }

      // ---- Wallet list, under the header ----
      Column {
        width: parent.width
        spacing: Style.spacing.md
        visible: root.pickingWallet && root.canPickWallet

        FieldLabel { text: "Switch to" }
        Flow {
          width: parent.width
          spacing: Style.spacing.md
          Repeater {
            model: root.st.wallets
            PanelButton {
              required property var modelData
              text: modelData.name
              selected: modelData.name === root.st.wallet
              onClicked: root.switchWallet(modelData.name)
            }
          }
        }
        Note { text: "Switching locks the open wallet. Each wallet has its own password." }
      }

      // ---- Create or restore ----
      Column {
        width: parent.width
        spacing: Style.spacing.xxxl
        visible: root.view === "setup"

        ButtonGroup {
          options: [{ value: "create", label: "New wallet" }, { value: "restore", label: "Restore from seed" }]
          value: root.setupMode
          focusable: false
          foreground: root.foreground
          accent: root.accent
          fontFamily: root.fontFamily
          onChanged: function(value) { root.setupMode = value }
        }

        Field {
          label: "Name for this wallet"
          visible: root.addingWallet
          GuardedTextField {
            id: nameField
            width: parent.width
            enabled: !root.busy
            opacity: enabled ? 1 : 0.45
            placeholderText: "tips"
            foreground: root.foreground
            accent: root.accent
          }
          Note { text: "Lowercase letters, digits and dashes. It gets its own seed and password." }
        }

        Field {
          label: "25-word seed"
          visible: root.setupMode === "restore"
          GuardedTextField {
            id: seedField
            width: parent.width
            enabled: !root.busy
            opacity: enabled ? 1 : 0.45
            password: true
            placeholderText: "Paste or type the 25 words"
            foreground: root.foreground
            accent: root.accent
          }
        }

        Field {
          label: "Restore height"
          visible: root.setupMode === "restore"
          GuardedTextField {
            id: heightField
            width: parent.width
            enabled: !root.busy
            opacity: enabled ? 1 : 0.45
            placeholderText: "Block number, or a date like 2024-03-15"
            foreground: root.foreground
            accent: root.accent
          }
          Note { text: "Use when the wallet was first made. Earlier is safe but slower; later can hide money." }
        }

        Field {
          label: "Password"
          GuardedTextField {
            id: newPassField
            width: parent.width
            enabled: !root.busy
            opacity: enabled ? 1 : 0.45
            password: true
            foreground: root.foreground
            accent: root.accent
          }
        }

        Field {
          label: "Repeat password"
          GuardedTextField {
            id: repeatPassField
            width: parent.width
            enabled: !root.busy
            opacity: enabled ? 1 : 0.45
            password: true
            foreground: root.foreground
            accent: root.accent
            onAccepted: root.submitSetup()
          }
          Note { text: "Encrypts the wallet file on this computer. It is not the seed and cannot bring a lost wallet back." }
        }

        Column {
          width: parent.width
          spacing: Style.spacing.lg

          PrimaryButton {
            width: parent.width
            text: root.settingUp ? root.busyLine
              : (root.setupMode === "restore" ? "Restore wallet" : "Create wallet")
            onClicked: root.submitSetup()
          }
          Note {
            visible: root.settingUp
            text: root.service && root.service.busyKind === "restore"
              ? "This can take a minute or more."
              : "This can take up to a minute. The seed appears next; have paper ready."
          }
          LinkButton {
            visible: root.addingWallet
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Cancel"
            onClicked: { root.clearMessages(); root.clearSecrets(); root.addingWallet = false }
          }
        }
      }

      // ---- Seed, shown once after creating ----
      Column {
        width: parent.width
        spacing: Style.spacing.xxxl
        visible: root.view === "seed"

        Body { text: "Write these 25 words down, in order, and keep them off this computer. Anyone who has them has the money, and they are the only way to get the wallet back." }

        Rectangle {
          width: parent.width
          height: seedGrid.implicitHeight + Style.spacing.xxl * 2
          radius: Style.cornerRadius
          color: Util.alpha(root.foreground, 0.05)
          border.width: 1
          border.color: Util.alpha(root.foreground, 0.1)

          Grid {
            id: seedGrid
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Style.spacing.xxl
            columns: 3
            rowSpacing: Style.spacing.md
            LayoutMirroring.enabled: false

            Repeater {
              model: Model.seedWords(root.seedInfo ? root.seedInfo.seed : "")
              Row {
                required property string modelData
                required property int index
                width: seedGrid.width / 3
                spacing: Style.spacing.md
                Text {
                  textFormat: Text.PlainText
                  width: Style.space(18)
                  horizontalAlignment: Text.AlignRight
                  text: String(index + 1)
                  color: root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  anchors.baseline: seedWord.baseline
                }
                Text {
                  id: seedWord
                  textFormat: Text.PlainText
                  text: modelData
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  font.bold: true
                }
              }
            }
          }
        }

        KeyValue {
          name: "Restore height"
          value: root.seedInfo ? String(root.seedInfo.restoreHeight) : ""
          strong: true
        }
        Note { text: "Keep this number with the words; restoring asks for it. Locking takes the words off the screen. To see them again, unlock and run omanero seed in a terminal." }

        PrimaryButton {
          width: parent.width
          text: "I wrote it down"
          onClicked: if (root.service) root.service.clearSeed()
        }
      }

      // ---- Locked ----
      Column {
        width: parent.width
        spacing: Style.spacing.xxxl
        visible: root.view === "locked"

        Body {
          visible: root.request !== null
          text: root.request ? "Unlock to pay " + Model.shortAddress(root.request.address)
            + (root.request.amount !== "" ? " " + root.request.amount + " XMR" : "") : ""
        }

        Body {
          visible: root.request === null && root.st.page.length > 0
          text: "Unlock to tip " + Model.tipNames(root.st.page)
        }

        Field {
          label: Model.walletLabel(root.st) !== "" ? "Password for " + Model.walletLabel(root.st) : "Wallet password"
          GuardedTextField {
            id: unlockField
            width: parent.width
            enabled: !root.busy
            opacity: enabled ? 1 : 0.45
            password: true
            foreground: root.foreground
            accent: root.accent
            onAccepted: root.submitUnlock()
          }
        }

        PrimaryButton {
          width: parent.width
          text: root.busy && root.service && root.service.busyKind === "unlock" ? root.busyLine : "Unlock"
          onClicked: root.submitUnlock()
        }
      }

      // ---- Wallet ----
      Column {
        width: parent.width
        spacing: Style.spacing.xxxl
        visible: root.view === "wallet"

        // Tabs: plain words with an accent bar under the open one.
        Item {
          id: tabStrip
          width: parent.width
          height: tabRow.height + tabLine.height
          readonly property var tabs: [
            { value: "send", label: "Send" },
            { value: "receive", label: "Receive" },
            { value: "history", label: "History" },
            { value: "plugins", label: "Authors" }
          ]
          readonly property Item currentTab: {
            var n = tabRepeater.count
            for (var i = 0; i < n; i++) {
              if (tabStrip.tabs[i].value === root.tab) return tabRepeater.itemAt(i)
            }
            return null
          }

          Row {
            id: tabRow
            spacing: Style.spacing.huge + Style.spacing.md

            Repeater {
              id: tabRepeater
              model: tabStrip.tabs

              Item {
                required property var modelData
                required property int index
                readonly property bool current: root.tab === modelData.value
                width: tabLabel.implicitWidth
                height: tabLabel.implicitHeight + Style.spacing.lg * 2

                Text {
                  id: tabLabel
                  textFormat: Text.PlainText
                  anchors.verticalCenter: parent.verticalCenter
                  text: modelData.label
                  color: parent.current || tabMouse.containsMouse ? root.foreground : root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  font.bold: parent.current
                }
                MouseArea {
                  id: tabMouse
                  anchors.fill: parent
                  anchors.margins: -Style.spacing.md
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  enabled: !root.review
                  onClicked: root.tab = modelData.value
                }
              }
            }
          }

          Rectangle {
            id: tabLine
            anchors.bottom: parent.bottom
            width: parent.width
            height: Math.max(1, Style.spacing.hairline)
            color: Util.alpha(root.foreground, 0.12)
          }

          Rectangle {
            anchors.bottom: parent.bottom
            height: Style.space(2)
            x: tabStrip.currentTab ? tabStrip.currentTab.x : 0
            width: tabStrip.currentTab ? tabStrip.currentTab.width : 0
            color: root.accent
            Behavior on x { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
          }
        }

        // -- Send: form
        Column {
          width: parent.width
          spacing: Style.spacing.xxxl
          visible: root.tab === "send" && !root.review && !root.receipt

          Column {
            width: parent.width
            spacing: Style.spacing.md
            visible: root.request === null && root.st.page.length > 0

            FieldLabel { text: "On the page in front" }
            Flow {
              width: parent.width
              spacing: Style.spacing.md
              Repeater {
                model: root.st.page
                PanelButton {
                  required property var modelData
                  text: "Tip " + Model.tipName(modelData)
                  selected: root.pickedTip !== null && root.pickedTip.address === modelData.address
                    && addressField.text === modelData.address
                  onClicked: root.pickTip(modelData)
                }
              }
            }
            Note {
              visible: root.pickedTip !== null && addressField.text === root.pickedTip.address
              text: root.pickedTip ? Model.tipNote(root.pickedTip) : ""
            }
          }

          Column {
            width: parent.width
            spacing: Style.spacing.md
            visible: root.request !== null

            FieldLabel { text: "From a payment link" }
            Body {
              visible: text !== ""
              text: root.request ? [root.request.recipient, root.request.description].filter(function(s) { return s !== "" }).join(": ") : ""
            }
            Note { text: "Check the address against the profile it came from. A link can name any address." }
          }

          Column {
            width: parent.width
            spacing: Style.spacing.md

            RowLayout {
              width: parent.width
              FieldLabel { text: "Pay to" }
              Item { Layout.fillWidth: true }
              LinkButton {
                visible: root.request !== null || addressField.text !== "" || amountField.text !== ""
                text: "Clear"
                onClicked: {
                  root.clearMessages()
                  if (root.request !== null && root.service) root.service.dismissRequest()
                  else root.resetSend()
                }
              }
            }
            GuardedTextField {
              id: addressField
              width: parent.width
              placeholderText: "Monero address"
              foreground: root.foreground
              accent: root.accent
            }
          }

          Column {
            width: parent.width
            spacing: Style.spacing.md

            RowLayout {
              width: parent.width
              FieldLabel { text: "Amount" }
              Item { Layout.fillWidth: true }
              FieldLabel { text: "Spendable " + root.st.unlockedBalance + " XMR" }
            }
            RowLayout {
              width: parent.width
              spacing: Style.spacing.md

              GuardedTextField {
                id: amountField
                Layout.fillWidth: true
                placeholderText: "0.05"
                foreground: root.foreground
                accent: root.accent
                onAccepted: root.submitReview()
              }
              PanelButton {
                Layout.fillHeight: true
                text: "Max"
                selected: Model.isEverything(amountField.text)
                onClicked: {
                  root.clearMessages()
                  amountField.text = Model.isEverything(amountField.text) ? "" : "all"
                }
              }
            }
            Note {
              visible: Model.isEverything(amountField.text)
              text: "Everything spendable. The network fee comes out of it."
            }
          }

          PrimaryButton {
            width: parent.width
            text: root.busy && root.service && root.service.busyKind === "preview" ? root.busyLine : "Review payment"
            onClicked: root.submitReview()
          }
        }

        // -- Send: review, nothing has left the wallet yet
        Column {
          width: parent.width
          spacing: Style.spacing.xxxl
          visible: root.tab === "send" && root.review !== null

          Rectangle {
            width: parent.width
            height: reviewCard.implicitHeight + Style.spacing.huge * 2
            radius: Style.cornerRadius
            color: Util.alpha(root.foreground, 0.05)
            border.width: 1
            border.color: Util.alpha(root.foreground, 0.1)

            Column {
              id: reviewCard
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.spacing.huge
              spacing: Style.spacing.xxl

              Column {
                width: parent.width
                spacing: Style.spacing.xs
                FieldLabel { text: root.review && root.review.everything ? "You are sending everything spendable" : "You are sending" }
                Row {
                  Text {
                    id: reviewAmount
                    textFormat: Text.PlainText
                    text: root.review ? root.review.amount : ""
                    color: root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.display
                    font.bold: true
                  }
                  Text {
                    textFormat: Text.PlainText
                    anchors.baseline: reviewAmount.baseline
                    leftPadding: Style.spacing.md
                    text: "XMR"
                    color: root.dim
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.title
                  }
                }
              }

              Column {
                width: parent.width
                spacing: Style.spacing.md
                FieldLabel { text: "To" }
                AddressBlock { address: root.review ? root.review.address : "" }
              }

              Hairline {}

              Column {
                width: parent.width
                spacing: Style.spacing.lg
                KeyValue { name: "Network fee"; value: root.review ? root.review.fee + " XMR" : "" }
                KeyValue {
                  visible: root.review !== null && root.review.transactions > 1
                  name: "Transactions"
                  value: root.review ? String(root.review.transactions) : ""
                }
                KeyValue { name: "Total"; strong: true; value: root.review ? root.review.total + " XMR" : "" }
              }
            }
          }

          Note {
            text: (root.review && root.review.everything && Model.sweepLeftover(root.st) !== ""
              ? Model.sweepLeftover(root.st) + " " : "")
              + "A Monero payment cannot be reversed. Check the first and last groups of the address."
          }

          RowLayout {
            width: parent.width
            spacing: Style.spacing.lg

            PanelButton {
              Layout.fillHeight: true
              text: "Back"
              onClicked: if (root.service) root.service.cancelReview()
            }
            PrimaryButton {
              Layout.fillWidth: true
              text: root.busy && root.service && root.service.busyKind === "relay" ? root.busyLine
                : root.review ? "Send " + root.review.amount + " XMR" : "Send"
              onClicked: if (root.service && !root.busy) root.service.relay()
            }
          }
        }

        // -- Send: done
        Column {
          width: parent.width
          spacing: Style.spacing.xxxl
          visible: root.tab === "send" && root.receipt !== null && !root.review

          Column {
            width: parent.width
            spacing: Style.spacing.xs
            FieldLabel {
              text: root.receipt && root.receipt.transactions > 1
                ? "Sent in " + root.receipt.transactions + " transactions" : "Sent"
            }
            Row {
              Text {
                id: sentAmount
                textFormat: Text.PlainText
                text: root.receipt ? root.receipt.amount : ""
                color: root.accent
                font.family: root.fontFamily
                font.pixelSize: Style.font.display
                font.bold: true
              }
              Text {
                textFormat: Text.PlainText
                anchors.baseline: sentAmount.baseline
                leftPadding: Style.spacing.md
                text: "XMR"
                color: root.dim
                font.family: root.fontFamily
                font.pixelSize: Style.font.title
              }
            }
          }

          Column {
            width: parent.width
            spacing: Style.spacing.md
            visible: txFlow.groups.length > 0

            RowLayout {
              width: parent.width
              FieldLabel { text: "Transaction id" }
              Item { Layout.fillWidth: true }
              LinkButton {
                text: root.copiedTx ? "Copied" : "Copy"
                onClicked: {
                  // Only a 64-character hex id gets this far; see Model.txGroups.
                  Util.execArgv(["wl-copy", "--", txFlow.groups.join("")])
                  root.copiedTx = true
                }
              }
            }
            Flow {
              id: txFlow
              readonly property var groups: Model.txGroups(root.receipt ? root.receipt.txHash : "")
              width: parent.width
              spacing: Style.spacing.md
              Repeater {
                model: txFlow.groups
                Text {
                  required property string modelData
                  textFormat: Text.PlainText
                  text: modelData
                  color: root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                }
              }
            }
          }

          Note { text: "It shows in History now and is confirmed after the next block, about two minutes." }

          PrimaryButton {
            width: parent.width
            text: "Done"
            onClicked: if (root.service) root.service.clearReceipt()
          }
        }

        // -- Receive
        Column {
          width: parent.width
          spacing: Style.spacing.xxxl
          visible: root.tab === "receive"

          RowLayout {
            width: parent.width
            spacing: Style.spacing.md

            Dropdown {
              id: receivePicker
              visible: root.st.subaddresses.length > 0
              Layout.fillWidth: true
              showLabel: false
              options: root.receiveOptions
              value: String(root.receiveIndex)
              foreground: root.foreground
              accent: root.accent
              fontFamily: root.fontFamily
              onChanged: function(value) {
                root.pickReceive(parseInt(value, 10) || 0)
                // Picking writes value directly, which drops the binding.
                receivePicker.value = Qt.binding(function() { return String(root.receiveIndex) })
              }
            }
            Text {
              textFormat: Text.PlainText
              visible: root.st.subaddresses.length === 0
              Layout.fillWidth: true
              text: "Main address"
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
              font.bold: true
            }
            PanelButton {
              visible: root.st.subaddresses.length < 50
              Layout.fillHeight: true
              text: root.addingAddress ? "Cancel" : "New address"
              onClicked: {
                root.clearMessages()
                labelField.text = ""
                root.addingAddress = !root.addingAddress
                if (root.addingAddress) labelField.forceActiveFocus()
                else keyCatcher.forceActiveFocus()
              }
            }
          }

          Column {
            width: parent.width
            spacing: Style.spacing.md
            visible: root.addingAddress && root.st.subaddresses.length < 50

            RowLayout {
              width: parent.width
              spacing: Style.spacing.md
              GuardedTextField {
                id: labelField
                Layout.fillWidth: true
                enabled: !root.busy
                opacity: enabled ? 1 : 0.45
                maximumLength: 40
                placeholderText: "Label, optional: X tips"
                foreground: root.foreground
                accent: root.accent
                onAccepted: root.makeAddress()
              }
              PrimaryButton {
                Layout.fillHeight: true
                text: root.busy && root.service && root.service.busyKind === "address" ? root.busyLine : "Make"
                onClicked: root.makeAddress()
              }
            }
            Note { text: "A subaddress pays into the same balance. Someone who pays two of your addresses cannot tell they are the same wallet, so give each place its own." }
          }

          RowLayout {
            width: parent.width
            spacing: Style.spacing.xxxl

            // Each module is a whole number of pixels so the code stays crisp.
            // The white card is a fixed size, so it does not jump while a new
            // code is drawn; the old one stays, dimmed, until then.
            Rectangle {
              id: qrCard
              readonly property int size: root.qr ? root.qr.size : 0
              readonly property int moduleSize: size > 0 ? Math.max(3, Math.floor(Style.space(172) / size)) : 0
              Layout.alignment: Qt.AlignTop
              Layout.preferredWidth: Math.max(Style.space(172), size * moduleSize)
              Layout.preferredHeight: Layout.preferredWidth
              color: size > 0 ? "white" : Util.alpha(root.foreground, 0.05)
              radius: Style.cornerRadius

              Text {
                textFormat: Text.PlainText
                visible: qrCard.size === 0
                anchors.centerIn: parent
                text: root.askedAmount === null ? "Check the amount" : "Drawing the code"
                color: root.dim
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
              }

              Grid {
                anchors.centerIn: parent
                width: qrCard.size * qrCard.moduleSize
                height: width
                columns: Math.max(1, qrCard.size)
                opacity: root.qrCurrent ? 1 : 0.25
                LayoutMirroring.enabled: false

                Repeater {
                  model: qrCard.size * qrCard.size

                  Rectangle {
                    required property int index
                    width: qrCard.moduleSize
                    height: qrCard.moduleSize
                    color: root.qr && root.qr.rows[Math.floor(index / qrCard.size)].charAt(index % qrCard.size) === "1"
                      ? "#000000" : "transparent"
                  }
                }
              }
            }

            ColumnLayout {
              Layout.fillWidth: true
              Layout.alignment: Qt.AlignTop
              spacing: Style.spacing.xxl

              AddressBlock {
                Layout.fillWidth: true
                address: root.receiveAddress
                fontSize: Style.font.bodySmall
              }

              Flow {
                Layout.fillWidth: true
                spacing: Style.spacing.md

                PanelButton {
                  text: root.copied ? "Copied" : "Copy address"
                  enabled: root.receiveAddress !== ""
                  onClicked: {
                    // The address is re-checked by Model.address and passed as one argument.
                    Util.execArgv(["wl-copy", "--", root.receiveAddress])
                    root.copied = true
                  }
                }
                PanelButton {
                  visible: root.receiveLink !== "" && root.askedAmount !== ""
                  text: root.copiedLink ? "Copied" : "Copy link"
                  onClicked: {
                    Util.execArgv(["wl-copy", "--", root.receiveLink])
                    root.copiedLink = true
                  }
                }
              }
            }
          }

          Column {
            width: parent.width
            spacing: Style.spacing.md

            RowLayout {
              width: parent.width
              spacing: Style.spacing.lg
              FieldLabel { text: "Ask for an amount" }
              Item { Layout.fillWidth: true }
              GuardedTextField {
                id: qrAmountField
                Layout.preferredWidth: Style.space(130)
                placeholderText: "optional"
                foreground: root.foreground
                accent: root.accent
              }
              FieldLabel { text: "XMR" }
            }
            Note {
              text: root.askedAmount === null
                ? "Write the amount with a dot for decimals, for example 0.05."
                : root.askedAmount !== ""
                ? "The code and Copy link carry this amount. The payer can still change it."
                : "Money sent here shows up after the next block, about two minutes."
            }
          }

          Note {
            visible: root.st.subaddresses.length >= 50
            text: "This wallet has 50 subaddresses, the most omanero makes, so a restore from the seed always finds them."
          }
        }

        // -- History
        Column {
          width: parent.width
          spacing: Style.spacing.lg
          visible: root.tab === "history"

          ListView {
            id: historyList
            width: parent.width
            height: Math.min(contentHeight, Style.space(380))
            visible: count > 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            model: root.historyRows
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            delegate: Item {
              required property var modelData
              required property int index
              width: historyList.width
              implicitHeight: historyRow.implicitHeight + Style.spacing.xxl * 2

              Hairline { visible: index > 0; anchors.top: parent.top }

              RowLayout {
                id: historyRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.spacing.xxl

                Column {
                  Layout.fillWidth: true
                  spacing: Style.spacing.xs
                  Text {
                    textFormat: Text.PlainText
                    width: parent.width
                    text: modelData.label
                    color: root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                    elide: Text.ElideRight
                  }
                  FieldLabel {
                    width: parent.width
                    visible: text !== ""
                    text: modelData.subtitle
                    elide: Text.ElideRight
                  }
                }
                Column {
                  spacing: Style.spacing.xs
                  Text {
                    textFormat: Text.PlainText
                    anchors.right: parent.right
                    text: modelData.title
                    color: modelData.incoming ? root.accent : root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                    font.bold: true
                  }
                  Text {
                    textFormat: Text.PlainText
                    anchors.right: parent.right
                    text: modelData.right
                    color: modelData.waiting ? root.foreground : root.dim
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.caption
                  }
                }
              }
            }
          }

          Column {
            width: parent.width
            spacing: Style.spacing.xxl
            visible: historyList.count === 0

            Body {
              color: root.dim
              text: root.service && root.service.transfersLoaded ? "No payments yet." : "Loading payments."
            }
            PanelButton {
              visible: root.service !== null && root.service.transfersLoaded
              text: "Show my address"
              onClicked: root.tab = "receive"
            }
          }

          RowLayout {
            width: parent.width
            Item { Layout.fillWidth: true }
            LinkButton {
              text: "Refresh"
              onClicked: if (root.service) root.service.loadHistory()
            }
          }
        }

        // -- Authors: tip the authors of the plugins and apps that are installed
        Column {
          width: parent.width
          spacing: Style.spacing.lg
          visible: root.tab === "plugins"

          ListView {
            id: pluginList
            width: parent.width
            height: Math.min(contentHeight, Style.space(380))
            visible: count > 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            model: root.service ? root.service.plugins : []
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            delegate: Item {
              required property var modelData
              required property int index
              width: pluginList.width
              implicitHeight: pluginRow.implicitHeight + Style.spacing.xxl * 2

              Hairline { visible: index > 0; anchors.top: parent.top }

              RowLayout {
                id: pluginRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.spacing.xxl

                Column {
                  Layout.fillWidth: true
                  spacing: Style.spacing.xs
                  Text {
                    textFormat: Text.PlainText
                    width: parent.width
                    text: modelData.name
                    color: root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                    elide: Text.ElideRight
                  }
                  FieldLabel {
                    width: parent.width
                    text: Model.pluginSubtitle(modelData)
                    elide: Text.ElideMiddle
                  }
                }
                PanelButton {
                  text: "Tip"
                  onClicked: root.pickPlugin(modelData)
                }
              }
            }
          }

          Body {
            visible: pluginList.count === 0
            color: root.dim
            text: root.service && root.service.pluginsLoaded
              ? "None of your installed plugins or apps lists a Monero address yet." : "Loading."
          }
          Note { text: "Plugins list an address in manifest.json, apps in their AppStream file. The README explains both." }
        }
      }

      // ---- Settings ----
      Column {
        width: parent.width
        spacing: Style.spacing.xxxl
        visible: root.view === "settings"

        Field {
          label: "Wallet"

          Flow {
            width: parent.width
            spacing: Style.spacing.md
            visible: root.st.wallets.length > 1

            Repeater {
              model: root.st.wallets

              PanelButton {
                required property var modelData
                text: modelData.name
                selected: modelData.name === root.st.wallet
                onClicked: root.switchWallet(modelData.name)
              }
            }
          }
          Note {
            visible: root.st.wallets.length > 1
            text: "Pressing another wallet locks this one and switches. Each has its own password."
          }

          RowLayout {
            width: parent.width
            spacing: Style.spacing.lg
            visible: !root.confirmRemove

            PanelButton {
              text: "Add a wallet"
              onClicked: root.startAddWallet()
            }
            Item { Layout.fillWidth: true }
            LinkButton {
              visible: root.st.walletExists
              foreground: Commons.Color.urgent
              text: "Remove this wallet"
              onClicked: { root.clearMessages(); root.confirmRemove = true }
            }
          }

          Rectangle {
            width: parent.width
            height: removeBox.implicitHeight + Style.spacing.xxl * 2
            visible: root.confirmRemove
            radius: Style.cornerRadius
            color: Util.alpha(Commons.Color.urgent, 0.08)
            border.width: 1
            border.color: Util.alpha(Commons.Color.urgent, 0.6)

            Column {
              id: removeBox
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.spacing.xxl
              spacing: Style.spacing.lg

              Body { text: "Remove the wallet " + root.st.wallet + " from omanero?" }
              Note {
                text: "Its files are moved aside, not deleted, but to reach the money again you need its 25-word seed. If you have not written the seed down, keep it and do that first."
              }
              RowLayout {
                width: parent.width
                spacing: Style.spacing.lg
                PanelButton {
                  text: "Keep"
                  onClicked: root.confirmRemove = false
                }
                Item { Layout.fillWidth: true }
                PanelButton {
                  text: "Remove " + root.st.wallet
                  foreground: Commons.Color.urgent
                  onClicked: if (root.service && !root.busy) root.service.removeWallet(root.st.wallet)
                }
              }
            }
          }
        }

        Hairline {}

        Field {
          label: "Network"
          ButtonGroup {
            options: [{ value: "mainnet", label: "Mainnet" }, { value: "stagenet", label: "Stagenet" }]
            value: root.draftNetwork
            focusable: false
            foreground: root.foreground
            accent: root.accent
            fontFamily: root.fontFamily
            onChanged: function(value) { root.draftNetwork = value }
          }
          Note { text: "Stagenet is play money for testing. Each network has its own wallet." }
        }

        Field {
          label: "Node"
          visible: root.draftNetwork === root.st.network
          GuardedTextField {
            id: nodeField
            width: parent.width
            placeholderText: root.st.nodes.length ? root.st.nodes[0] : "host:port"
            foreground: root.foreground
            accent: root.accent
          }
          Column {
            width: parent.width
            spacing: Style.spacing.xxs
            Repeater {
              model: root.st.nodes
              delegate: Button {
                required property var modelData
                required property int index
                width: parent.width
                text: modelData
                leftAlign: true
                selected: nodeField.text.trim() === modelData || (nodeField.text.trim() === "" && index === 0)
                foreground: root.foreground
                accent: root.accent
                fontFamily: root.fontFamily
                fontSize: Style.font.bodySmall
                onClicked: nodeField.text = index === 0 ? "" : modelData
              }
            }
          }
          Note { text: "Any public node works; these are the ones Cake Wallet ships. A node sees your IP address and the payments you send through it, never your keys." }
        }

        Note {
          visible: root.draftNetwork !== root.st.network
          text: "Save to switch network. You can pick a node for it afterwards."
        }

        NumberField {
          id: lockField
          width: parent.width
          label: "Lock after idle minutes (0 for never)"
          from: 0
          to: 1440
          stepSize: 5
          foreground: root.foreground
          accent: root.accent
          fontFamily: root.fontFamily
          onModified: function(v) { lockField.value = v }
          // Same clipboard guard as GuardedTextField: the spin box's text
          // input is editable only while it has focus.
          field.editable: lockField.field.activeFocus
        }

        Column {
          width: parent.width
          spacing: Style.spacing.lg
          Note { text: "Changing the network or the node locks the wallet." }
          PrimaryButton {
            width: parent.width
            text: root.busy && root.service && root.service.busyKind === "config" ? root.busyLine : "Save"
            onClicked: root.saveSettings()
          }
        }
      }

      // ---- Progress and errors, shared by every view ----
      FieldLabel {
        // Commands with their own busy button say it there.
        visible: root.busyText !== "" && ["create", "restore", "unlock", "preview", "relay", "address"]
          .indexOf(root.service ? root.service.busyKind : "") === -1
          && !(root.view === "settings" && root.service && root.service.busyKind === "config")
        text: root.busyLine
      }

      Rectangle {
        width: parent.width
        height: errorLine.implicitHeight + Style.spacing.lg * 2
        visible: root.errorText !== "" && root.busyText === ""
        radius: Style.cornerRadius
        color: Util.alpha(Commons.Color.urgent, 0.1)

        Rectangle {
          width: Style.space(3)
          height: parent.height
          radius: Style.cornerRadius
          color: Commons.Color.urgent
        }

        Text {
          id: errorLine
          textFormat: Text.PlainText
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          anchors.leftMargin: Style.spacing.xxl
          anchors.rightMargin: Style.spacing.lg
          text: root.errorText
          color: root.foreground
          wrapMode: Text.WordWrap
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
        }
      }
    }
  }
}
