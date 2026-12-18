// Opens and closes the dialog of the explanation of the terms (evms/_explanation).
//
// <dialog> is the browser's own modal: showModal() takes care of the backdrop, of Esc and of
// keeping the keyboard inside the dialog, so this only connects the button at the top right of
// the main page to it. One listener on the page, so it also works for a dialog that is added
// later.
(function () {
  "use strict"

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
