defmodule AppWeb.BookTransfersLiveTest do
  use AppWeb.ConnCase, async: true

  import App.Books.MembersFixtures
  import App.BooksFixtures
  import App.TransfersFixtures
  import Phoenix.LiveViewTest

  setup [:register_and_log_in_user, :book_with_member_context]

  describe "Transfers list" do
    test "lists book money transfers", %{conn: conn, book: book, member: member} do
      money_transfer = money_transfer_fixture(book, tenant_id: member.id)

      other_book = book_fixture()

      other_money_transfer =
        money_transfer_fixture(other_book,
          tenant_id: member.id,
          label: "Other book money transfer"
        )

      {:ok, _index_live, html} = live(conn, ~p"/books/#{book}/transfers")

      assert html =~ "Transfers"
      assert html =~ money_transfer.label
      refute html =~ other_money_transfer.label
    end

    test "allows to go to edit form", %{conn: conn, book: book, member: member} do
      money_transfer = money_transfer_fixture(book, tenant_id: member.id)

      {:ok, index_live, html} = live(conn, ~p"/books/#{book}/transfers")

      assert html =~ "Transfers"
      assert html =~ money_transfer.label

      {:ok, _edit_live, html} =
        index_live
        |> element(".button", "Edit")
        |> render_click()
        |> follow_redirect(conn, ~p"/books/#{book}/transfers/#{money_transfer}/edit")

      assert html =~ "Save"
      assert html =~ "<form"
      assert html =~ money_transfer.label
    end

    test "allows to delete a transfer", %{conn: conn, book: book, member: member} do
      money_transfer = money_transfer_fixture(book, tenant_id: member.id)

      {:ok, index_live, html} = live(conn, ~p"/books/#{book}/transfers")

      assert html =~ "Transfers"
      assert html =~ money_transfer.label

      html =
        index_live
        |> element(".button", "Delete")
        |> render_click()

      refute html =~ money_transfer.label
    end
  end

  describe "List filters" do
    # The id is used as the key to store the filters in the browser
    test "are scoped by book", %{conn: conn, book: book} do
      {:ok, index_live, _html} = live(conn, ~p"/books/#{book}/transfers")

      assert has_element?(index_live, "form#transfers-filters-#{book.id}")
    end

    test "does not list archived members in the created by filter", %{conn: conn, book: book} do
      archived_member =
        book_member_fixture(book,
          nickname: "Archived member",
          archived_at: NaiveDateTime.utc_now(:second)
        )

      {:ok, _index_live, html} = live(conn, ~p"/books/#{book}/transfers")

      refute html =~ archived_member.nickname
    end
  end

  # Depends on :register_and_log_in_user
  defp book_with_member_context(%{user: user} = context) do
    book = book_fixture()
    member = book_member_fixture(book, user_id: user.id)

    Map.merge(context, %{
      book: book,
      member: member
    })
  end
end
