defmodule AppWeb.BooksLiveTest do
  use AppWeb.ConnCase, async: true

  import App.Books.MembersFixtures
  import App.BooksFixtures
  import Phoenix.LiveViewTest

  setup :register_and_log_in_user

  test "lists all accounts_books", %{conn: conn, user: user} do
    book = book_fixture()
    _member = book_member_fixture(book, user_id: user.id)

    {:ok, _index_live, html} = live(conn, ~p"/books")

    assert html =~ book.name
  end

  test "links to books transfers", %{conn: conn, user: user} do
    book = book_fixture()
    _member = book_member_fixture(book, user_id: user.id)

    {:ok, index_live, _html} = live(conn, ~p"/books")

    assert {:ok, _, html} =
             index_live
             |> element("[href='/books/#{book.id}']", book.name)
             |> render_click()
             |> follow_redirect(conn, ~p"/books/#{book.id}")

    assert html =~ book.name
  end

  test "lists closed books in a separate section", %{conn: conn, user: user} do
    open_book = book_fixture(name: "Open book")
    _member = book_member_fixture(open_book, user_id: user.id)
    closed_book = book_fixture(name: "Closed book", closed_at: ~N[2020-01-01 00:00:00])
    _member = book_member_fixture(closed_book, user_id: user.id)

    {:ok, index_live, _html} = live(conn, ~p"/books")

    assert has_element?(index_live, "#books", open_book.name)
    refute has_element?(index_live, "#books", closed_book.name)

    assert has_element?(index_live, "#closed-books summary", "Closed books (1)")
    assert has_element?(index_live, "#closed-books", closed_book.name)
    refute has_element?(index_live, "#closed-books", open_book.name)
  end

  test "hides the closed books section if there are none", %{conn: conn, user: user} do
    book = book_fixture()
    _member = book_member_fixture(book, user_id: user.id)

    {:ok, index_live, _html} = live(conn, ~p"/books")

    refute has_element?(index_live, "#closed-books")
  end
end
