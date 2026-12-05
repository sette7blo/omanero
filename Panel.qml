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
  // home, or one of the pages: send | receive | history | plugins
  property string tab: "home"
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
    if (kind === "browserSet") return "Changing the browser extension"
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

  readonly property var pageOrder: ["home", "send", "receive", "history", "plugins"]
  readonly property bool onPage: root.view === "wallet" && root.tab !== "home"

  function stepTab(direction) {
    if (root.view !== "wallet" || root.review) return
    var i = Math.max(0, root.pageOrder.indexOf(root.tab))
    root.tab = root.pageOrder[(i + direction + root.pageOrder.length) % root.pageOrder.length]
  }

  // Back from a page to home; a payment under review goes back to its form.
  function goBack() {
    if (root.review) { if (root.service) root.service.cancelReview(); return }
    if (root.receipt && root.service) root.service.clearReceipt()
    if (root.addingAddress) { root.addingAddress = false; keyCatcher.forceActiveFocus() }
    root.tab = "home"
  }

  // 1 to 4 open a page, 0 goes home, W opens the wallet list, L (with Shift) locks. Plain l
  // belongs to the shell's h/l movement, which steps through the tabs.
  function handleKey(text) {
    var tab = Model.tabForKey(text)
    if (tab !== "" && root.view === "wallet" && !root.review) { root.tab = tab; return }
    if (text === "0" && root.view === "wallet" && !root.review) { root.goBack(); return }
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
      || Model.amountCheck(amountField.text, root.st.unlockedBalance)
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
    if (root.service) root.service.loadBrowser()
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
    if (root.opened && root.view === "wallet" && (root.tab === "history" || root.tab === "home")
        && root.service && !root.service.transfersLoaded) root.service.loadHistory()
  }

  onRequestIdChanged: applyRequest()
  onTabChanged: {
    // A field on the page being left must not keep focus while hidden; see
    // GuardedTextField. Callers that focus a field on the new page do it after.
    if (root.typing) keyCatcher.forceActiveFocus()
    root.addingAddress = false
    clearMessages(); loadHistoryIfShown(); loadPluginsIfShown(); pageIn.restart()
  }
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
        // Opening again starts at home, unless a payment is half done.
        if (!root.review && !root.receipt) root.tab = "home"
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

  // A Material Design icon from the theme's Nerd Font.
  component Glyph: Text {
    property string code: ""
    textFormat: Text.PlainText
    text: code
    color: root.foreground
    font.family: root.fontFamily
    font.pixelSize: Style.font.icon
  }

  // One payment: direction mark, what and when, amount and state.
  component TransferRow: Item {
    id: transfer
    property var row: ({})
    implicitHeight: transferLayout.implicitHeight + Style.spacing.xl * 2

    RowLayout {
      id: transferLayout
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.spacing.xxl

      Rectangle {
        Layout.alignment: Qt.AlignVCenter
        implicitWidth: Style.space(28)
        implicitHeight: implicitWidth
        radius: width / 2
        color: Util.alpha(transfer.row.incoming ? root.accent : root.foreground, transfer.row.incoming ? 0.16 : 0.08)
        Glyph {
          anchors.centerIn: parent
          code: transfer.row.incoming ? "\u{f0045}" : "\u{f005d}"
          color: transfer.row.incoming ? root.accent : root.foreground
          font.pixelSize: Style.font.body
        }
      }
      Column {
        Layout.fillWidth: true
        spacing: Style.spacing.xs
        Text {
          textFormat: Text.PlainText
          width: parent.width
          text: transfer.row.label || ""
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          elide: Text.ElideRight
        }
        FieldLabel {
          width: parent.width
          visible: text !== ""
          text: transfer.row.subtitle || ""
          elide: Text.ElideRight
        }
      }
      Column {
        spacing: Style.spacing.xs
        Text {
          textFormat: Text.PlainText
          anchors.right: parent.right
          text: transfer.row.title || ""
          color: transfer.row.incoming ? root.accent : root.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          font.bold: true
        }
        Text {
          textFormat: Text.PlainText
          anchors.right: parent.right
          text: transfer.row.right || ""
          color: transfer.row.waiting ? root.foreground : root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
        }
      }
    }
  }

  // The two big actions on the home screen.
  component ActionTile: Rectangle {
    id: tile
    property string label: ""
    property string code: ""
    property bool filled: false
    signal clicked()

    implicitHeight: tileRow.implicitHeight + Style.spacing.xxl * 2
    radius: Style.cornerRadius
    readonly property color ink: filled ? Commons.Color.background : root.foreground
    color: filled
      ? (tileMouse.pressed ? Qt.darker(root.accent, 1.2) : tileMouse.containsMouse ? Qt.lighter(root.accent, 1.12) : root.accent)
      : (tileMouse.pressed ? Util.alpha(root.foreground, 0.14) : tileMouse.containsMouse ? Util.alpha(root.foreground, 0.09) : Util.alpha(root.foreground, 0.05))
    border.width: filled ? 0 : 1
    border.color: Util.alpha(root.foreground, 0.14)
    scale: tileMouse.pressed ? 0.98 : 1
    Behavior on color { ColorAnimation { duration: Style.duration(120) } }
    Behavior on scale { NumberAnimation { duration: Style.duration(140) } }

    Row {
      id: tileRow
      anchors.centerIn: parent
      spacing: Style.spacing.lg
      Glyph {
        anchors.verticalCenter: parent.verticalCenter
        code: tile.code
        color: tile.ink
        font.pixelSize: Style.font.iconLarge
      }
      Text {
        textFormat: Text.PlainText
        anchors.verticalCenter: parent.verticalCenter
        text: tile.label
        color: tile.ink
        font.family: root.fontFamily
        font.pixelSize: Style.font.title
        font.bold: true
      }
    }
    MouseArea {
      id: tileMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: tile.clicked()
    }
  }

  // A line under a field that says whether what is typed will do.
  component CheckLine: Row {
    property string message: ""
    property bool ok: false
    visible: message !== ""
    spacing: Style.spacing.md
    Rectangle {
      visible: parent.ok
      width: Style.space(6)
      height: width
      radius: width / 2
      color: root.accent
      anchors.verticalCenter: parent.verticalCenter
    }
    Text {
      textFormat: Text.PlainText
      text: parent.message
      color: parent.ok ? root.dim : Commons.Color.urgent
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
    }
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
        else if (root.onPage) root.goBack()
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

      // ---- Top bar: where you are, and the wallet-wide controls ----
      RowLayout {
        width: parent.width
        spacing: Style.spacing.lg

        PanelActionButton {
          visible: root.onPage
          iconText: "\u{f0141}"
          tooltipText: "Back (Esc)"
          foreground: root.foreground
          fontFamily: root.fontFamily
          onClicked: root.goBack()
        }
        MoneroIcon {
          visible: !root.onPage
          size: Style.font.iconLarge
          iconColor: root.view === "wallet" ? root.accent : root.foreground
          strokeWidth: 1.9
        }

        // On home the wallet name, which opens the wallet list when there is more than one.
        Item {
          Layout.fillWidth: true
          implicitHeight: titleRow.implicitHeight

          Row {
            id: titleRow
            spacing: Style.spacing.sm
            Text {
              id: titleText
              textFormat: Text.PlainText
              anchors.verticalCenter: parent.verticalCenter
              text: root.onPage ? ({ send: "Send", receive: "Receive", history: "History", plugins: "Tip authors" })[root.tab]
                : root.view === "wallet" || root.view === "locked" ? (root.st.wallets.length > 1 ? root.st.wallet : "Monero")
                : root.view === "settings" ? "Settings"
                : root.view === "seed" ? "Your seed"
                : root.view === "setup" ? (root.addingWallet ? "Add a wallet" : "Set up Monero")
                : "Monero"
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.title
              font.bold: true
            }
            Glyph {
              visible: root.canPickWallet && !root.onPage
              anchors.verticalCenter: parent.verticalCenter
              code: root.pickingWallet ? "\u{f0143}" : "\u{f0140}"
              color: root.dim
            }
          }
          MouseArea {
            anchors.fill: titleRow
            enabled: root.canPickWallet && !root.onPage
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root.pickingWallet = !root.pickingWallet
          }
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

      Note {
        visible: text !== ""
        text: root.view === "setup" || root.view === "settings" ? Model.networkLine(root.st).replace(" via ", "\nvia ") : ""
      }

      // ---- Wallet list ----
      Column {
        width: parent.width
        spacing: Style.spacing.md
        visible: root.pickingWallet && root.canPickWallet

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

      // ---- Wallet tools missing ----
      Column {
        width: parent.width
        spacing: Style.spacing.lg
        visible: root.view === "missing"

        Body { text: "The Monero wallet tools are not installed yet." }
        Note { text: "Run the installer in a terminal. It lists what is missing and asks before it installs anything:" }
        Note {
          text: "~/.config/omarchy/plugins/io.github.sette7blo.omanero/install.sh"
          font.family: "monospace"
          wrapMode: Text.WrapAnywhere
        }
        Note { text: "Only the wallet part is used. No blockchain is downloaded and no node runs on this computer." }
      }

      // ---- Locked ----
      Column {
        width: parent.width
        spacing: Style.spacing.xxxl
        visible: root.view === "locked"

        Item { width: 1; height: Style.spacing.lg }

        Rectangle {
          anchors.horizontalCenter: parent.horizontalCenter
          width: Style.space(56)
          height: width
          radius: width / 2
          color: Util.alpha(root.accent, 0.12)
          border.width: 1
          border.color: Util.alpha(root.accent, 0.5)
          Glyph {
            anchors.centerIn: parent
            code: "\u{f033e}"
            color: root.accent
            font.pixelSize: Style.font.display
          }
        }

        Column {
          width: parent.width
          spacing: Style.spacing.sm
          Text {
            textFormat: Text.PlainText
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: root.request ? "Unlock to pay " + Model.shortAddress(root.request.address)
                + (root.request.amount !== "" ? " " + root.request.amount + " XMR" : "")
              : root.st.page.length > 0 ? "Unlock to tip " + Model.tipNames(root.st.page)
              : "Wallet locked"
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.heading
            font.bold: true
          }
          Text {
            textFormat: Text.PlainText
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            text: Model.networkLine(root.st)
            color: root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
          }
        }

        GuardedTextField {
          id: unlockField
          width: parent.width
          enabled: !root.busy
          opacity: enabled ? 1 : 0.45
          password: true
          placeholderText: "Password"
          foreground: root.foreground
          accent: root.accent
          onAccepted: root.submitUnlock()
        }

        PrimaryButton {
          width: parent.width
          text: root.busy && root.service && root.service.busyKind === "unlock" ? root.busyLine : "Unlock"
          onClicked: root.submitUnlock()
        }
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
          CheckLine {
            message: repeatPassField.text === "" ? "" : repeatPassField.text === newPassField.text ? "Passwords match" : "The two passwords do not match."
            ok: repeatPassField.text === newPassField.text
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

      // ---- Wallet: home and its pages ----
      Item {
        id: walletArea
        width: parent.width
        height: walletPages.implicitHeight
        visible: root.view === "wallet"

        transform: Translate { id: pageShift }
        ParallelAnimation {
          id: pageIn
          NumberAnimation { target: walletArea; property: "opacity"; from: 0.0; to: 1; duration: Style.duration(170); easing.type: Easing.OutCubic }
          NumberAnimation { target: pageShift; property: "x"; from: root.tab === "home" ? -Style.space(10) : Style.space(10); to: 0; duration: Style.duration(170); easing.type: Easing.OutCubic }
        }

        Column {
          id: walletPages
          width: parent.width
          spacing: Style.spacing.xxxl

          // ---------------- Home ----------------
          Column {
            width: parent.width
            spacing: Style.spacing.xxxl
            visible: root.tab === "home"

            // The balance card: the one loud thing on the panel.
            Rectangle {
              width: parent.width
              height: balanceCol.implicitHeight + Style.spacing.huge * 2
              radius: Style.cornerRadius
              color: Util.alpha(root.accent, 0.09)
              border.width: 1
              border.color: Util.alpha(root.accent, 0.3)

              Column {
                id: balanceCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: Style.spacing.huge
                spacing: Style.spacing.md

                Row {
                  Text {
                    id: wholeText
                    textFormat: Text.PlainText
                    text: root.balance.whole
                    color: root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: Math.round(Style.font.displayLarge * 1.3)
                    font.bold: true
                  }
                  Text {
                    textFormat: Text.PlainText
                    anchors.baseline: wholeText.baseline
                    text: root.balance.fraction
                    color: root.dim
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.display
                    font.bold: true
                  }
                  Text {
                    textFormat: Text.PlainText
                    anchors.baseline: wholeText.baseline
                    leftPadding: Style.spacing.lg
                    text: "XMR"
                    color: root.accent
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.heading
                    font.bold: true
                  }
                }

                RowLayout {
                  width: parent.width
                  spacing: Style.spacing.lg

                  Rectangle {
                    id: toneDot
                    implicitWidth: Style.space(7)
                    implicitHeight: implicitWidth
                    radius: width / 2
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
                    textFormat: Text.PlainText
                    Layout.fillWidth: true
                    text: Model.syncLine(root.st)
                    color: root.dim
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                    elide: Text.ElideRight
                  }
                  // Stagenet is play money; it is named wherever the balance is.
                  Rectangle {
                    visible: root.st.network === "stagenet"
                    implicitWidth: stagenetText.implicitWidth + Style.spacing.lg * 2
                    implicitHeight: stagenetText.implicitHeight + Style.spacing.xxs * 2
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
                  visible: root.pending !== ""
                  width: parent.width
                  wrapMode: Text.WordWrap
                  text: root.st.unlockedBalance + " XMR spendable now, " + root.pending + " on the way"
                  color: root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                }
              }
            }

            RowLayout {
              width: parent.width
              spacing: Style.spacing.lg
              ActionTile {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                label: "Send"
                code: "\u{f005d}"
                filled: true
                onClicked: root.tab = "send"
              }
              ActionTile {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                label: "Receive"
                code: "\u{f0045}"
                onClicked: root.tab = "receive"
              }
            }

            // Something on the page in front, or a payment link, waiting to be paid.
            Rectangle {
              width: parent.width
              visible: root.request !== null || root.st.page.length > 0
              height: tipRow.implicitHeight + Style.spacing.xl * 2
              radius: Style.cornerRadius
              color: tipMouse.containsMouse ? Util.alpha(root.foreground, 0.08) : "transparent"
              border.width: 1
              border.color: Util.alpha(root.accent, 0.6)

              RowLayout {
                id: tipRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: Style.spacing.xxl
                spacing: Style.spacing.xxl
                Glyph { code: "\u{f02d1}"; color: root.accent }
                Text {
                  textFormat: Text.PlainText
                  Layout.fillWidth: true
                  elide: Text.ElideRight
                  text: root.request ? "Pay " + (root.request.recipient || Model.shortAddress(root.request.address))
                    + (root.request.amount !== "" ? " " + root.request.amount + " XMR" : "")
                    : "Tip " + Model.tipNames(root.st.page)
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                }
                Glyph { code: "\u{f0142}"; color: root.dim }
              }
              MouseArea {
                id: tipMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  root.tab = "send"
                  if (root.request === null && root.st.page.length === 1) root.pickTip(root.st.page[0])
                }
              }
            }

            Column {
              width: parent.width
              spacing: 0

              RowLayout {
                width: parent.width
                FieldLabel { text: "Recent" }
                Item { Layout.fillWidth: true }
                LinkButton {
                  visible: root.historyRows.length > 0
                  text: "All payments"
                  onClicked: root.tab = "history"
                }
              }

              Repeater {
                model: root.historyRows.slice(0, 4)
                Column {
                  required property var modelData
                  required property int index
                  width: parent.width
                  Hairline { visible: index > 0 }
                  TransferRow { width: parent.width; row: modelData }
                }
              }

              Text {
                textFormat: Text.PlainText
                visible: root.historyRows.length === 0
                topPadding: Style.spacing.lg
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.service && root.service.transfersLoaded
                  ? "No payments yet. Receive shows your address and a QR code to share." : "Loading payments."
                color: root.dim
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
              }
            }

            Hairline {}

            Item {
              width: parent.width
              height: authorsRow.implicitHeight
              RowLayout {
                id: authorsRow
                width: parent.width
                spacing: Style.spacing.xxl
                Glyph { code: "\u{f02d5}"; color: authorsMouse.containsMouse ? root.foreground : root.dim }
                Text {
                  textFormat: Text.PlainText
                  Layout.fillWidth: true
                  text: "Tip the authors of your plugins and apps"
                  color: authorsMouse.containsMouse ? root.foreground : root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  elide: Text.ElideRight
                }
                Glyph { code: "\u{f0142}"; color: root.dim }
              }
              MouseArea {
                id: authorsMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.tab = "plugins"
              }
            }
          }

          // ---------------- Send: form ----------------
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
              CheckLine {
                readonly property var check: Model.addressCheck(addressField.text, root.st.network)
                message: check.text
                ok: check.ok
              }
            }

            Column {
              width: parent.width
              spacing: Style.spacing.md

              RowLayout {
                width: parent.width
                FieldLabel { text: "Amount" }
                Item { Layout.fillWidth: true }
                FieldLabel { text: root.st.unlockedBalance + " XMR spendable" }
              }
              RowLayout {
                width: parent.width
                spacing: Style.spacing.md

                GuardedTextField {
                  id: amountField
                  Layout.fillWidth: true
                  placeholderText: "0.00"
                  font.pixelSize: Style.font.heading
                  font.bold: true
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
              CheckLine {
                message: Model.isEverything(amountField.text)
                  ? "Everything spendable. The network fee comes out of it."
                  : Model.amountCheck(amountField.text, root.st.unlockedBalance)
                ok: Model.isEverything(amountField.text)
              }
            }

            PrimaryButton {
              width: parent.width
              text: root.busy && root.service && root.service.busyKind === "preview" ? root.busyLine : "Review payment"
              onClicked: root.submitReview()
            }
          }

          // ---------------- Send: review, nothing has left the wallet yet ----------------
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
                      font.pixelSize: Style.font.displayLarge
                      font.bold: true
                    }
                    Text {
                      textFormat: Text.PlainText
                      anchors.baseline: reviewAmount.baseline
                      leftPadding: Style.spacing.md
                      text: "XMR"
                      color: root.accent
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.title
                      font.bold: true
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

          // ---------------- Send: done ----------------
          Column {
            width: parent.width
            spacing: Style.spacing.xxxl
            visible: root.tab === "send" && root.receipt !== null && !root.review

            Column {
              width: parent.width
              spacing: Style.spacing.lg

              Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Style.space(56)
                height: width
                radius: width / 2
                color: Util.alpha(root.accent, 0.14)
                Glyph {
                  anchors.centerIn: parent
                  code: "\u{f012c}"
                  color: root.accent
                  font.pixelSize: Style.font.display
                }
              }
              Text {
                textFormat: Text.PlainText
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.receipt ? root.receipt.amount + " XMR sent" : ""
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.display
                font.bold: true
              }
              Text {
                textFormat: Text.PlainText
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: (root.receipt && root.receipt.transactions > 1 ? "In " + root.receipt.transactions + " transactions. " : "")
                  + "Confirmed after the next block, about two minutes."
                color: root.dim
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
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

            PrimaryButton {
              width: parent.width
              text: "Done"
              onClicked: root.goBack()
            }
          }

          // ---------------- Receive ----------------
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

            // The code centred on its white card, the address under it.
            Rectangle {
              id: qrCard
              readonly property int size: root.qr ? root.qr.size : 0
              readonly property int moduleSize: size > 0 ? Math.max(3, Math.floor(Style.space(196) / size)) : 0
              anchors.horizontalCenter: parent.horizontalCenter
              width: Math.max(Style.space(196), size * moduleSize)
              height: width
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

            Item {
              width: parent.width
              height: receiveBlock.implicitHeight
              AddressBlock {
                id: receiveBlock
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width, Style.space(330))
                address: root.receiveAddress
              }
            }

            RowLayout {
              width: parent.width
              spacing: Style.spacing.lg

              PrimaryButton {
                Layout.fillWidth: true
                text: root.copied ? "Copied" : "Copy address"
                enabled: root.receiveAddress !== "" && !root.busy
                onClicked: {
                  // The address is re-checked by Model.address and passed as one argument.
                  Util.execArgv(["wl-copy", "--", root.receiveAddress])
                  root.copied = true
                }
              }
              PanelButton {
                visible: root.receiveLink !== "" && root.askedAmount !== ""
                Layout.fillHeight: true
                text: root.copiedLink ? "Copied" : "Copy link"
                onClicked: {
                  Util.execArgv(["wl-copy", "--", root.receiveLink])
                  root.copiedLink = true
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

          // ---------------- History ----------------
          Column {
            width: parent.width
            spacing: Style.spacing.lg
            visible: root.tab === "history"

            ListView {
              id: historyList
              width: parent.width
              height: Math.min(contentHeight, Style.space(460))
              visible: count > 0
              clip: true
              boundsBehavior: Flickable.StopAtBounds
              interactive: contentHeight > height
              model: root.historyRows
              ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

              section.property: "day"
              section.delegate: Text {
                required property string section
                textFormat: Text.PlainText
                width: historyList.width
                topPadding: Style.spacing.xl
                bottomPadding: Style.spacing.xs
                text: section
                color: root.dim
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
                font.bold: true
              }

              delegate: TransferRow {
                required property var modelData
                width: historyList.width
                row: modelData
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

          // ---------------- Authors ----------------
          Column {
            width: parent.width
            spacing: Style.spacing.lg
            visible: root.tab === "plugins"

            Note { text: "Plugins and apps you have installed that list a Monero address for their author." }

            ListView {
              id: pluginList
              width: parent.width
              height: Math.min(contentHeight, Style.space(420))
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
                implicitHeight: pluginRow.implicitHeight + Style.spacing.xl * 2

                Hairline { visible: index > 0; anchors.top: parent.top }

                RowLayout {
                  id: pluginRow
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.spacing.xxl

                  Rectangle {
                    implicitWidth: Style.space(28)
                    implicitHeight: implicitWidth
                    radius: Style.cornerRadius
                    color: Util.alpha(root.foreground, 0.08)
                    Text {
                      textFormat: Text.PlainText
                      anchors.centerIn: parent
                      text: String(modelData.name).charAt(0).toUpperCase()
                      color: root.foreground
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.body
                      font.bold: true
                    }
                  }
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

        Field {
          label: "Browser extension"
          ButtonGroup {
            options: [{ value: "off", label: "Off" }, { value: "on", label: "On" }]
            value: root.service ? root.service.browserState : ""
            focusable: false
            foreground: root.foreground
            accent: root.accent
            fontFamily: root.fontFamily
            onChanged: function(value) {
              if (root.service && !root.busy && value !== root.service.browserState) root.service.setBrowser(value === "on")
            }
          }
          Note { text: "Tip controls on X and GitHub. On adds omanero's extension to your browser flags and lets it reach the wallet; Off removes only omanero's entries. Restart the browser after changing it." }
          Note {
            visible: root.service && root.service.browserNotes.length > 0
            text: root.service ? root.service.browserNotes.join("\n") : ""
          }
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
