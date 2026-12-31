// Opens and closes the dialog of the explanation of the terms (evms/_explanation).
//
// <dialog> is the browser's own modal: showModal() takes care of the backdrop, of Esc and of
// keeping the keyboard inside the dialog, so this only connects the button at the top right of
// the main page to it. One listener on the page, so it also works for a dialog that is added
// later.
//
// It also places the popover of the explanation of a section (evm_section_head), which the
// browser itself opens and closes.
(function () {
  "use strict"

  // The popover of the explanation of a section opens below its "?" button (the browser would
  // put it in the middle of the window). The event does not bubble, so it is caught on the way down.
  document.addEventListener("beforetoggle", function (event) {
    var popover = event.target
    if (event.newState !== "open" || !popover.matches(".evm-help-pop")) return

    var button = document.querySelector('.evm-help[popovertarget="' + popover.id + '"]')
    if (!button) return

    var box = button.getBoundingClientRect()
    var page = document.documentElement.clientWidth
    var width = Math.min(420, page - 16)
    popover.style.position = "absolute"
    popover.style.inset = "auto"
    popover.style.margin = "0"
    popover.style.top = (box.bottom + window.scrollY + 8) + "px"
    popover.style.left = (Math.max(8, Math.min(box.left, page - width - 8)) + window.scrollX) + "px"
  }, true)

  document.addEventListener("click", function (event) {
    var opener = event.target.closest("[data-evm-dialog-open]")
    if (opener) {
      event.preventDefault()
      var dialog = document.getElementById(opener.dataset.evmDialogOpen)
      if (dialog && typeof dialog.showModal === "function") dialog.showModal()
      return
    }

    var closer = event.target.closest("[data-evm-dialog-close]")
    if (closer) {
      closer.closest("dialog").close()
      return
    }

    // A click outside the box of the dialog (on the backdrop) is a click on the dialog itself.
    if (event.target.matches("dialog.evm-explanation-dialog")) event.target.close()
  })
})()
