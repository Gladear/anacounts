defmodule App.Books do
  @moduledoc """
  The Book context. Create, update, delete, and find books.
  """

  import Ecto.Query

  alias App.Accounts.User
  alias App.Books.Book
  alias App.Books.BookMember
  alias App.Books.InvitationToken
  alias App.Repo
  alias App.Transfers.MoneyTransfer

  ## Database getters

  @doc """
  Gets a single book.

  Raises `Ecto.NoResultsError` if the book does not exist.
  """
  @spec get_book!(Book.id()) :: Book.t()
  def get_book!(id), do: Repo.get!(Book, id)

  @doc """
  Gets a single book if it belongs to the user.

  Returns `nil` if the book does not exist or does not belong to the user.
  """
  @spec get_book_of_user(Book.id(), User.t()) :: Book.t() | nil
  def get_book_of_user(id, %User{} = user) do
    user
    |> books_of_user_query()
    |> Repo.get(id)
  end

  @doc """
  Gets a single book if it belongs to the user.

  Raises `Ecto.NoResultsError` if the book does not exist or does not belong to the user.
  """
  @spec get_book_of_user!(Book.id(), User.t()) :: Book.t() | nil
  def get_book_of_user!(id, %User{} = user) do
    user
    |> books_of_user_query()
    |> Repo.get!(id)
  end

  @doc """
  Get all books a specific user belongs to, last created first.
  """
  @spec list_books_of_user(User.t()) :: [Book.t()]
  def list_books_of_user(%User{} = user) do
    user
    |> books_of_user_query()
    |> order_by([book: book], desc: book.inserted_at)
    |> Repo.all()
  end

  # Returns a query that fetches all books a user belongs to.
  @spec books_of_user_query(User.t()) :: Ecto.Query.t()
  defp books_of_user_query(%User{} = user) do
    from [book: book] in Book.base_query(),
      join: member in BookMember,
      as: :current_member,
      on: member.book_id == book.id,
      where: member.user_id == ^user.id
  end

  ## Creation

  @doc """
  Creates a book.
  """
  @spec create_book(map(), User.t()) ::
          {:ok, Book.t()}
          | {:error, Ecto.Changeset.t(Book.t())}
          | {:error, Ecto.Changeset.t(BookMember.t())}
  def create_book(attrs, %User{} = creator) do
    result =
      Ecto.Multi.new()
      |> Ecto.Multi.insert(:book, Book.name_changeset(%Book{}, attrs))
      |> Ecto.Multi.insert(:creator, fn %{book: book} ->
        member = %BookMember{
          book_id: book.id,
          user_id: creator.id
        }

        BookMember.nickname_changeset(member, attrs)
      end)
      |> Repo.transact()

    case result do
      {:ok, %{book: book}} -> {:ok, book}
      {:error, :book, changeset, _changes} -> {:error, changeset}
      {:error, :creator, changeset, _changes} -> {:error, changeset}
    end
  end

  ## Name update

  @doc """
  Updates a book.
  """
  @spec update_book_name(Book.t(), map()) :: {:ok, Book.t()} | {:error, Ecto.Changeset.t()}
  def update_book_name(book, attrs) do
    book
    |> Book.name_changeset(attrs)
    |> Repo.update()
  end

  ## Deletion

  @doc """
  Deletes a book.
  """
  @spec delete_book!(Book.t()) :: Book.t()
  def delete_book!(%Book{} = book) do
    {:ok, book} =
      Repo.transact(fn ->
        # Book members are referenced by the following foreign keys, restricting their
        # deletion to avoid data inconsistencies:
        # - money_transfers_tenant_id_fkey (ON DELETE RESTRICT)
        # - money_transfers_creator_id_fkey (ON DELETE RESTRICT)
        # - transfers_peers_member_id_fkey (ON DELETE RESTRICT)
        #
        # Money transfers must therefore be deleted before book members to ensure members
        # are no longer "tenant", "creator" or "peer", and can safely be deleted.
        book |> MoneyTransfer.transfers_of_book_query() |> Repo.delete_all()
        book |> BookMember.book_query() |> Repo.delete_all()

        {:ok, Repo.delete!(book)}
      end)

    book
  end

  ## Close / Reopen

  @doc """
  Closes a book.
  """
  @spec close_book!(Book.t()) :: Book.t()
  def close_book!(%{closed_at: nil} = book) do
    book
    |> Book.close_changeset()
    |> Repo.update!()
  end

  @doc """
  Re-opens a book after it has been closed.
  """
  @spec reopen_book!(Book.t()) :: Book.t()
  def reopen_book!(%{closed_at: closed_at} = book) when closed_at != nil do
    book
    |> Book.reopen_changeset()
    |> Repo.update!()
  end

  @doc """
  Checks if a book is closed.
  """
  @spec closed?(Book.t()) :: boolean()
  def closed?(book) do
    book.closed_at != nil
  end

  ## Invitations

  @doc """
  Get the invitation token of the book, that shall be used to invite users to the book.
  """
  @spec get_book_invitation_token(Book.t()) :: String.t()
  def get_book_invitation_token(book) do
    get_book_token(book) || insert_book_token(book)
  end

  defp get_book_token(book) do
    invitation_token =
      book
      |> InvitationToken.book_tokens_query()
      |> Repo.one()

    invitation_token && Base.url_encode64(invitation_token.token, padding: false)
  end

  defp insert_book_token(book) do
    {encoded_token, invitation_token} = InvitationToken.build_invitation_token(book)
    Repo.insert!(invitation_token)
    encoded_token
  end

  @doc """
  Get the book linked to an invitation token. Returns `nil` if the token is invalid,
  not found, or expired.
  """
  @spec get_book_by_invitation_token(String.t()) :: Book.t() | nil
  def get_book_by_invitation_token(invitation_token) do
    case InvitationToken.verify_invitation_token_query(invitation_token) do
      {:ok, query} -> Repo.one(query)
      :error -> nil
    end
  end
end
