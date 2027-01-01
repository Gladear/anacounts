defmodule AppWeb.BooksLive do
  @moduledoc """
  The book index live view.
  List all books the user is member of.
  """

  use AppWeb, :live_view

  alias App.Books
  alias App.Books.Book

  @impl Phoenix.LiveView
  def render(assigns) do
    ~H"""
    <div class="app-page">
      <header class="flex justify-between">
        <h1 class="title-1">{@page_title}</h1>
        <.button kind={:ghost} navigate={~p"/users/settings"} class="p-2">
          <.icon name={:user_circle} />
          {gettext("My account")}
        </.button>
      </header>
      <main>
        <.alert_flash flash={@flash} kind={:error} class="mb-4" />

        <.link navigate={~p"/books/new"}>
          <.tile kind={:primary}>
            <.icon name={:plus} />
            {gettext("Create a new book")}
          </.tile>
        </.link>

        <div id="books">
          <.book_tile :for={book <- @open_books} book={book} />
        </div>

        <%!-- `open` is only set by the browser, keep it when LiveView patches the page --%>
        <details
          :if={@closed_books != []}
          id="closed-books"
          class="group mt-8"
          phx-mounted={JS.ignore_attributes("open")}
        >
          <summary class="flex items-center gap-2 cursor-pointer">
            <.icon name={:chevron_down} class="transition-transform group-open:rotate-180" />
            <span class="label">
              {gettext("Closed books (%{count})", count: length(@closed_books))}
            </span>
          </summary>
          <.book_tile :for={book <- @closed_books} book={book} />
        </details>
      </main>
    </div>
    """
  end

  attr :book, Book, required: true

  defp book_tile(assigns) do
    ~H"""
    <.link id={"books-#{@book.id}"} navigate={~p"/books/#{@book.id}"}>
      <.tile class="mt-4">
        <span class="label grow leading-none line-clamp-2">{@book.name}</span>
        <.button kind={:ghost}>
          Open <.icon name={:chevron_right} />
        </.button>
      </.tile>
    </.link>
    """
  end

  @impl Phoenix.LiveView
  def mount(_params, _session, socket) do
    {closed_books, open_books} =
      socket.assigns.current_user
      |> Books.list_books_of_user()
      |> Enum.split_with(&Books.closed?/1)

    socket =
      assign(socket,
        page_title: gettext("My books"),
        open_books: open_books,
        closed_books: closed_books
      )

    {:ok, socket}
  end
end
