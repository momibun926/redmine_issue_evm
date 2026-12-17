// The option fields of the EVM pages (app/views/common/_option_field.erb): the date of the
// device, and the buttons "Apply" and "Clear".
//
// The view only gives the data, in attributes of the form #query_form:
//   data-evm-server-date  the basis date the server has used
//   data-evm-use-device-date  present when no basis date was asked for
(function () {
  "use strict"

  // Today's date (YYYY-MM-DD) on the device that shows this page.
  function browserToday() {
    const now = new Date()
    const month = String(now.getMonth() + 1).padStart(2, "0")
    const day = String(now.getDate()).padStart(2, "0")
    return `${now.getFullYear()}-${month}-${day}`
  }

  // The server only knows its own clock (or the time zone of the account), so when no basis
  // date is given the date of the device is used: open the page again with it, unless it is
  // the date the server has used already.
  function useDeviceDate(form) {
    const today = browserToday()
    if (today === form.dataset.evmServerDate) { return }
    const url = new URL(window.location.href)
    url.searchParams.set("basis_date", today)
    window.location.replace(url.toString())
  }

  document.addEventListener("DOMContentLoaded", () => {
    const form = document.getElementById("query_form")
    if (!form) { return }

    if ("evmUseDeviceDate" in form.dataset) { useDeviceDate(form) }

    // "Apply": send the form of the options.
    const apply = form.querySelector("[data-evm-apply]")
    if (apply) {
      apply.addEventListener("click", (event) => {
        event.preventDefault()
        form.requestSubmit()
      })
    }

    // "Clear": the page of today's date of the device, without the other options (but the page
    // the chain of pages was opened from: back_url).
    const clear = form.querySelector("[data-evm-clear]")
    if (clear) {
      clear.addEventListener("click", () => {
        const search = new URLSearchParams({ basis_date: browserToday() })
        const backUrl = new URLSearchParams(window.location.search).get("back_url")
        if (backUrl) { search.set("back_url", backUrl) }
        clear.search = `?${search}`
      })
    }
  })
})()
