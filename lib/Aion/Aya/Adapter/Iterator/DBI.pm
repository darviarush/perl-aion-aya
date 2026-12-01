package Aion::Aya::Adapter::Iterator::DBI;

use common::sense;

use Coro qw//;
use Scalar::Util qw//;
use List::Util qw/first/;
use DBI qw//;

use aliased 'Aion::Aya::Iterator';
use aliased 'Aion::Aya::Query';
use aliased 'Aion::Aya::Transaction';

use Aion::Types qw/Nat/;

use Aion::Env::Etc MAX_FREE_CONNECTS => (isa => Nat, default => 10, key => 'aion.aya.max_free_connects');

use Aion -role;

with 'Aion::Aya::Adapter';

has dsn => (is => 'ro', isa => Str, default => sub { shift->default_dsn });
has login => (is => 'ro', isa => Maybe[Str]);
has password => (is => 'ro', isa => Maybe[Str]);
has attr => (is => 'ro', isa => HashRef);

# Свободные коннекты
has free_connects => (is => 'ro', isa => ArrayRef['DBI::db'], lazy => 0, default => sub {+[]});

# Максимум свободных коннектов
has max_free_connects => (is => 'ro', isa => Nat, default => MAX_FREE_CONNECTS);

# В транзакции по адресу coro
has in_transaction => (is => 'ro', isa => HashRef[Transaction]);

# DSN по умолчанию для диалекта; переопределяется драйвером (MemAdapter -> DBI:Mem:)
sub default_dsn { '' }

# Адрес текущего Coro
sub coro_current { pack 'J', Scalar::Util::refaddr $Coro::current }

# Устанавливает транзакцию
sub begin_transaction {
	my ($self, $transaction) = @_;
	die 'Transaction beginned!' if $self->{in_transaction}{$transaction->coro_current_addr};
	$self->{in_transaction}{$transaction->coro_current_addr} = $transaction;
	$self
}

# Комитит транзакцию
sub commit {
	my ($self, $transaction) = @_;
	my $old_transaction = delete $self->{in_transaction}{$transaction->coro_current_addr};
	die 'Other transaction beginned. Commit failed!' if $old_transaction != $transaction;
	for my $dbh (@{$transaction->{connects}}) {
		$dbh->commit;
		$self->finish($dbh);
	}
	$self
}

# Откатывает транзакцию
sub rollback {
	my ($self, $transaction) = @_;
	my $old_transaction = delete $self->{in_transaction}{$transaction->coro_current_addr};
	die 'Other transaction beginned. Rollback failed!' if $old_transaction != $transaction;
	for my $dbh (@{$transaction->{connects}}) {
		$dbh->rollback;
		$self->finish($dbh);
	}
	$self
}

# Коннект
sub connect {
	my ($self) = @_;

	my $free_connects = $self->{free_connects};
	while(my $dbh = shift @$free_connects) {
		return $dbh if $self->ping($dbh);
		$dbh->disconnect;
	}

	my $dbh = $self->make_connect;

	if(my $transaction = $self->{in_transaction}{&coro_current}) {
		$transaction->add_connect($dbh);
	}

	$dbh
}

# Вернуть коннект
sub finish {
	my ($self, $dbh) = @_;
	my $transaction = $self->{in_transaction}{&coro_current};
	return $self if $transaction && first { $_ == $dbh } @{$transaction->{connects}};

	my $free_connects = $self->{free_connects};
	$dbh->disconnect, return $self if @$free_connects >= $self->{max_free_connects};
	push @$free_connects, $dbh;

	$self
}

# Порождает итератор для сырого запроса
sub raw_iterator :Isa(Me => Str => Object[Iterator]) {
	my ($self, $sql) = @_;
	Iterator->new(adapter => $self, session => { sql => $sql });
}

# Порождает итератор
sub iterator :Isa(Me => Object['Aion::Aya::Query'] => Object[Iterator]) {
	my ($self, $query) = @_;
	Iterator->new(adapter => $self, session => { query => $query });
}

# Следующая строка из сессии
sub next :Isa(Me => HashRef => Any) {
	my ($self, $session) = @_;

	$session->{dbh} //= $self->connect;
	$session->{sth} //= do {
		my $query = $session->{sql} // $self->transformator->transform($session->{query});
		$self->prepare($session->{dbh}, $query);
	};

	my $row = $self->fetchrow($session->{sth});
	if(defined $row) {
		if($session->{sql}) { $row }
		else {
			my $class = $self->_entity_class($session->{query}, $row);
			$class->new(%$row);
		}
	} else {
		$session->{sth}->finish;
		delete $session->{sth};
		$self->finish($session->{dbh});
		delete $session->{dbh};
		$row
	}
}

# Для выполнения insert/update/delete
sub execute :Isa(Me => Object['Aion::Aya::Query'] => PositiveInt) {
	my ($self, $query) = @_;
	
	my $sql = $self->transformator->transform($query);
	my $dbh = $self->connect;
	my $rows_affected = $self->do($dbh, $sql);
	$self->finish($dbh);
	int $rows_affected;
}

# Выполнить операцию. Для расширения при наследовании
sub do {
	my ($self, $dbh, $sql) = @_;
	$dbh->do($sql);
}

# Получить следующую строку в виде хеша. Для расширения при наследовании
sub fetchrow {
	my ($self, $sth) = @_;
	$sth->fetchrow_hashref;
}

# Создание sth. Для расширения при наследовании
sub prepare {
	my ($self, $dbh, $sql) = @_;
	my $sth = $dbh->prepare($sql);
	$sth->execute;
	$sth
}

# Создание нового dbh. Для расширения при наследовании
sub make_connect {
	my ($self) = @_;
	
	DBI->connect(
		$self->{dsn},
		$self->{login},
		$self->{password},
		+{
			%{$self->{attr}},
			RaiseError => 1,
			PrintError => 0,
		}
	);
}

# Пинг. Для расширения при наследовании
sub ping {
	my ($self, $dbh) = @_;
	$dbh->ping or return '';
	$dbh->{AutoCommit} = 1;
}

1;

__END__

=encoding utf-8

=head1 NAME

Aion::Aya::Adapter::Iterator::DBI - adapter to DBI: connection pool, transactions and iterators by SELECT

=head1 SYNOPSIS

File lib/DBIExample.pm:

	package DBIExample;
	use common::sense;
	
	use DBI;
	use Aion::Aya::Adapter::Iterator::DBI;
	use Aion::Aya::Adapter::Transform::SQL;
	use Aion::Aya::Iterator;
	
	# Iterator — роль, конструктор создаёт Aion::initialize
	Aion::Aya::Iterator->Aion::initialize;
	
	package DBIExample::Book {
		use Aion with => 'Aion::Aya';
		use Aion::Types;
	
		presents 'book';
	
		has title => (is => 'ro', isa => Str, col => 1);
	}
	
	package DBIExample;
	
	# DBD::Mem хранит данные в соединении, поэтому соединение создаём сами и держим в пуле
	our $adapter = bless {
		dsn => 'DBI:Mem:',
		attr => {},
		free_connects => [],
		max_free_connects => 10,
		in_transaction => {},
		transformator => Aion::Aya::Adapter::Transform::SQL->new,
	}, 'Aion::Aya::Adapter::Iterator::DBI';
	
	our $dbh = $adapter->make_connect;
	$dbh->do('CREATE TABLE book (title text)');
	$dbh->do("INSERT INTO book VALUES ('Clarissa')");
	push @{$adapter->free_connects}, $dbh;
	
	1;



	use DBIExample;
	
	my $iterator = $DBIExample::adapter->raw_iterator('SELECT title FROM book');
	
	ref $iterator    # -> 'Aion::Aya::Iterator'
	$iterator->next->{title} # -> 'Clarissa'
	$iterator->next  # -> undef

=head1 DESCRIPTION

C<Aion::Aya::Adapter::Iterator::DBI> is an implementation of the C<Aion::Aya::Adapter> role on top of C<DBI>. He can:

=over

=item * keep a B<pool of connections> (C<free_connects>/C<max_free_connects>) and issue them via C<connect>, return via C<finish>;

=item * conduct B<transactions> tied to the current C<Coro> fiber (C<in_transaction>);

=item * generate B<iterators> (C<iterator> by C<Aion::Aya::Query>, C<raw_iterator> by SQL) and move them along rows (C<next>);

=item * execute B<DML> (C<execute>) and return the number of affected rows.

=back

Working with the database is included in overridden hook methods: C<make_connect>, C<prepare>, C<fetchrow>, C<do>, C<ping>, C<default_dsn>. The dialect driver (C<Aion::Aya::Adapter::MemAdapter> for C<DBI:Mem:>) inherits this adapter and changes them (for example, C<default_dsn>).

The iterator session is a hash that the adapter fills lazily into C<next>: C<dbh> (connection), C<sth> (prepared query), and C<query> (query object) or C<sql> (prepared SQL).

=head1 FEATURES

=head2 dsn

Connection DSN. Default is the result of C<default_dsn>.

=head2 login

Login (may be missing).

=head2 password

Password (may be missing).

=head2 attr

Additional attributes C<< DBI-E<gt>connect >>. The adapter sets C<RaiseError>/C<PrintError> itself.

=head2 free_connects

Pool of free connections (C<dbh>). On C<connect> they are issued, on C<finish> they are returned.

=head2 max_free_connects

Maximum connections in the pool (default 10, configured with the C<aion.aya.max_free_connects> key). When the pool is full, C<finish> closes the connection.

=head2 in_transaction

Open transactions at the address of the current C<Coro> (see C<coro_current>).

=head1 SUBROUTINES

=head2 default_dsn ()

Default DSN for dialect. In the base class - an empty string; driver overrides (C<MemAdapter> → C<DBI:Mem:>).

	bless({}, 'Aion::Aya::Adapter::Iterator::DBI')->default_dsn # -> ''

=head2 coro_current ()

Address of the current C<Coro> fiber as a string (C<pack 'J', refaddr $Coro::current>). Transactions are carried out on it.

	length bless({}, 'Aion::Aya::Adapter::Iterator::DBI')->coro_current # -> 8

=head2 begin_transaction ($transaction)

Logs a transaction for the current C<Coro>. If a transaction in this fiber is already open, the exception is C<Transaction begun!>.

=head2 commit ($transaction)

Commits a transaction: commits all its connections and returns them to the pool. If there is no transaction - C<Other transaction begun. Commit failed!>.

=head2 rollback ($transaction)

Rolls back a transaction similar to C<commit>.

=head2 connect ()

Issues a connection: first looks for a live connection (C<ping>) in C<free_connects>, otherwise creates C<make_connect>. If a transaction is open, a new connection is added to it.

	use DBIExample;
	
	my $dbh = $DBIExample::adapter->connect;
	
	ref $dbh # -> 'DBI::db'

=head2 finish ($dbh)

Returns the connection to the pool (or closes if the pool is full). The connection belonging to the open transaction is not touched.

	use DBIExample;
	
	$DBIExample::adapter->finish($DBIExample::dbh);
	
	scalar @{$DBIExample::adapter->free_connects} # -> 1

=head2 raw_iterator ($sql)

Spawns C<Aion::Aya::Iterator> for ready SQL: C<< session =E<gt> { sql =E<gt> $sql } >>. C<next> gives raw strings (C<HashRef>).

	use DBIExample;
	
	my $iterator = $DBIExample::adapter->raw_iterator('SELECT title FROM book');
	
	ref $iterator # -> 'Aion::Aya::Iterator'

=head2 iterator ($query)

Spawns C<Aion::Aya::Iterator> for C<Aion::Aya::Query>: C<< session =E<gt> { query =E<gt> $query } >>. In C<next>, SQL is obtained from C<< transformator-E<gt>transform >>, and the rows become objects of the C<< $query-E<gt>from >> class (or proxy-derived).

	use DBIExample;
	use Aion::Aya::Query;
	
	my $iterator = $DBIExample::adapter->iterator(Aion::Aya::Query->new(from => 'DBIExample::Book'));
	
	ref $iterator # -> 'Aion::Aya::Iterator'

=head2 next ($session)

The following line is from the session.

	use DBIExample;
	
	my $iterator = $DBIExample::adapter->raw_iterator('SELECT title FROM book');
	my $row = $iterator->next;
	
	$row->{title} # -> 'Clarissa'
	$iterator->next # -> undef

Logics:

=over

=item 1. on the first call, opens a connection (C<dbh>) and prepares a request (C<sth>), if there are none;

=item 2. takes a line using C<fetchrow>;

=item 3. if there is a line - for C<sql> it gives the hash, for C<query> it gives the entity;

=item 4. if there are no lines, closes C<sth>, returns C<dbh> to the pool and C<undef>; the next call will open the connection again.

=back

=head2 execute ($query)

Performs C<insert>/C<update>/C<delete>: turns the query into SQL, takes a connection, calls C<do>, returns the connection to the pool. Returns the number of rows affected (C<int>).

=head2 do ($dbh, $sql)

Performs an operation on a connection (C<< $dbh-E<gt>do($sql) >>). Hook for heirs.

=head2 fetchrow ($sth)

Reads a string as a hash (C<fetchrow_hashref>). Hook for heirs.

=head2 prepare ($dbh, $sql)

Prepares and runs the request, returning C<sth>. Hook for heirs.

=head2 make_connect ()

Creates a new connection via C<< DBI-E<gt>connect >> with C<dsn>/C<login>/C<password>/C<attr> and C<< RaiseError =E<gt> 1, PrintError =E<gt> 0 >>. Hook for heirs.

	use DBIExample;
	
	my $dbh = $DBIExample::adapter->make_connect;
	
	ref $dbh # -> 'DBI::db'

=head2 ping ($dbh)

Checks the connection (C<< $dbh-E<gt>ping >>) and enables C<AutoCommit>. Hook for heirs.

	use DBIExample;
	
	$DBIExample::adapter->ping($DBIExample::dbh) # -> 1

=head1 GOTCHAS

=over

=item * B<< C<new> does not appear itself. >> The package is a role (C<use Aion -role>), and the role C<Aion> does not put C<new>. C<Aion::Aya::Adapter::Iterator::DBI> does not have C<new> until C<Aion::initialize> is called, and even then it requires implementing C<next_val>. Also, C<next> in the role of C<Aion::Aya::Adapter> is declared as C<Hashref> (not C<HashRef>), so C<with> gives C<Signature mismatch>. In the examples, the object is created using C<bless>.

=item * B<< Role feature methods are not available on a C<bless> object. >> C<transformator> is declared in the C<Aion::Aya::Adapter> role, so its getter exists only in the class assembled by C<Aion::initialize>. On a C<bless> object, C<< $self-E<gt>{transformator} >> is called directly; in the examples, C<transformator> is not needed, since C<raw_iterator> is used.

=item * B<< C<DBD::Mem> stores data in a connection. >> Therefore C<connect> after C<make_connect> creates a B<new> connection and the tables are not visible. In the examples, the connection is placed in C<free_connects> so that C<connect> returns exactly that. On a real basis this is not necessary.

=item * B<< C<MemAdapter> does not rise. >> C<< Aion::Aya::Adapter::MemAdapter-E<gt>new >> falls (C<Requires subroutine iterator!>), so in the examples the adapter is created C<bless>.

=item * B<< C<next> is one-time only. >> After C<undef> the session is released; the next C<next> will start the query over (if the query is reproducible) rather than continuing the cursor.

=back

=head1 AUTHOR

Yaroslav O. Kosmina L<mailto:dart@cpan.org>

=head1 LICENSE

⚖ B<Perl5>

=head1 COPYRIGHT

The Aion::Aya::Adapter::Iterator::DBI module is copyright © 2026 Yaroslav O. Kosmina. Rusland. All rights reserved.
