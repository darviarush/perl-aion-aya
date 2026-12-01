use common::sense; use open qw/:std :utf8/;  use Carp qw//; use Cwd qw//; use File::Basename qw//; use File::Find qw//; use File::Slurper qw//; use File::Spec qw//; use File::Path qw//; use Scalar::Util qw//;  use Test::More 0.98;  use String::Diff qw//; use Data::Dumper qw//; use Term::ANSIColor qw//;  BEGIN { 	$SIG{__DIE__} = sub { 		my ($msg) = @_; 		if(ref $msg) { 			$msg->{STACKTRACE} = Carp::longmess "?" if "HASH" eq Scalar::Util::reftype $msg; 			die $msg; 		} else { 			die Carp::longmess defined($msg)? $msg: "undef" 		} 	}; 	 	my $t = File::Slurper::read_text(__FILE__); 	 	my @dirs = File::Spec->splitdir(File::Basename::dirname(Cwd::abs_path(__FILE__))); 	my $project_dir = File::Spec->catfile(@dirs[0..$#dirs-5]); 	my $project_name = $dirs[$#dirs-5]; 	my @test_dirs = @dirs[$#dirs-5+2 .. $#dirs];  	$ENV{TMPDIR} = $ENV{LIVEMAN_TMPDIR} if exists $ENV{LIVEMAN_TMPDIR};  	my $dir_for_tests = File::Spec->catfile(File::Spec->tmpdir, ".liveman", $project_name, join("!", @test_dirs, File::Basename::basename(__FILE__))); 	 	File::Find::find(sub { chmod 0700, $_ if !/^\.{1,2}\z/ }, $dir_for_tests), File::Path::rmtree($dir_for_tests) if -e $dir_for_tests; 	File::Path::mkpath($dir_for_tests); 	 	chdir $dir_for_tests or die "chdir $dir_for_tests: $!"; 	 	push @INC, "$project_dir/lib", "lib"; 	 	$ENV{PROJECT_DIR} = $project_dir; 	$ENV{DIR_FOR_TESTS} = $dir_for_tests; 	 	while($t =~ /^#\@> (.*)\n((#>> .*\n)*)#\@< EOF\n/gm) { 		my ($file, $code) = ($1, $2); 		$code =~ s/^#>> //mg; 		File::Path::mkpath(File::Basename::dirname($file)); 		File::Slurper::write_text($file, $code); 	} }  my $white = Term::ANSIColor::color('BRIGHT_WHITE'); my $red = Term::ANSIColor::color('BRIGHT_RED'); my $green = Term::ANSIColor::color('BRIGHT_GREEN'); my $reset = Term::ANSIColor::color('RESET'); my @diff = ( 	remove_open => "$white\[$red", 	remove_close => "$white]$reset", 	append_open => "$white\{$green", 	append_close => "$white}$reset", );  sub _string_diff { 	my ($got, $expected, $chunk) = @_; 	$got = substr($got, 0, length $expected) if $chunk == 1; 	$got = substr($got, -length $expected) if $chunk == -1; 	String::Diff::diff_merge($got, $expected, @diff) }  sub _struct_diff { 	my ($got, $expected) = @_; 	String::Diff::diff_merge( 		Data::Dumper->new([$got], ['diff'])->Indent(0)->Useqq(1)->Dump, 		Data::Dumper->new([$expected], ['diff'])->Indent(0)->Useqq(1)->Dump, 		@diff 	) }  # 
# # NAME
# 
# Aion::Aya::Adapter::Iterator::DBI - адаптер на DBI: пул соединений, транзакции и итераторы по SELECT
# 
# # SYNOPSIS
# 
# Файл lib/DBIExample.pm:
#@> lib/DBIExample.pm
#>> package DBIExample;
#>> use common::sense;
#>> 
#>> use DBI;
#>> use Aion::Aya::Adapter::Iterator::DBI;
#>> use Aion::Aya::Adapter::Transform::SQL;
#>> use Aion::Aya::Iterator;
#>> 
#>> # Iterator — роль, конструктор создаёт Aion::initialize
#>> Aion::Aya::Iterator->Aion::initialize;
#>> 
#>> package DBIExample::Book {
#>> 	use Aion with => 'Aion::Aya';
#>> 	use Aion::Types;
#>> 
#>> 	presents 'book';
#>> 
#>> 	has title => (is => 'ro', isa => Str, col => 1);
#>> }
#>> 
#>> package DBIExample;
#>> 
#>> # DBD::Mem хранит данные в соединении, поэтому соединение создаём сами и держим в пуле
#>> our $adapter = bless {
#>> 	dsn => 'DBI:Mem:',
#>> 	attr => {},
#>> 	free_connects => [],
#>> 	max_free_connects => 10,
#>> 	in_transaction => {},
#>> 	transformator => Aion::Aya::Adapter::Transform::SQL->new,
#>> }, 'Aion::Aya::Adapter::Iterator::DBI';
#>> 
#>> our $dbh = $adapter->make_connect;
#>> $dbh->do('CREATE TABLE book (title text)');
#>> $dbh->do("INSERT INTO book VALUES ('Clarissa')");
#>> push @{$adapter->free_connects}, $dbh;
#>> 
#>> 1;
#@< EOF
# 
subtest 'SYNOPSIS' => sub { 
use DBIExample;

my $iterator = $DBIExample::adapter->raw_iterator('SELECT title FROM book');

local ($::_g0 = do {ref $iterator}, $::_e0 = do {'Aion::Aya::Iterator'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, 'ref $iterator    # -> \'Aion::Aya::Iterator\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;
local ($::_g0 = do {$iterator->next->{title}}, $::_e0 = do {'Clarissa'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, '$iterator->next->{title} # -> \'Clarissa\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;
local ($::_g0 = do {$iterator->next}, $::_e0 = do {undef}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, '$iterator->next  # -> undef' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# # DESCRIPTION
# 
# `Aion::Aya::Adapter::Iterator::DBI` — реализация роли `Aion::Aya::Adapter` поверх `DBI`. Он умеет:
# 
# - держать **пул соединений** (`free_connects`/`max_free_connects`) и выдавать их через `connect`, возвращать через `finish`;
# - вести **транзакции**, привязанные к текущему волокну `Coro` (`in_transaction`);
# - порождать **итераторы** (`iterator` по `Aion::Aya::Query`, `raw_iterator` по SQL) и двигать их по строкам (`next`);
# - выполнять **DML** (`execute`) и отдавать число затронутых строк.
# 
# Работа с БД вынесена в переопределяемые методы-«хуки»: `make_connect`, `prepare`, `fetchrow`, `do`, `ping`, `default_dsn`. Драйвер диалекта (`Aion::Aya::Adapter::MemAdapter` для `DBI:Mem:`) наследует этот адаптер и меняет их (например, `default_dsn`).
# 
# Сессия итератора — хеш, который адаптер наполняет лениво в `next`: `dbh` (соединение), `sth` (подготовленный запрос), а также `query` (объект запроса) или `sql` (готовый SQL).
# 
# # FEATURES
# 
# ## dsn
# 
# DSN соединения. По умолчанию — результат `default_dsn`.
# 
# ## login
# 
# Логин (может отсутствовать).
# 
# ## password
# 
# Пароль (может отсутствовать).
# 
# ## attr
# 
# Дополнительные атрибуты `DBI->connect`. `RaiseError`/`PrintError` адаптер выставляет сам.
# 
# ## free_connects
# 
# Пул свободных соединений (`dbh`). При `connect` они выдаются, при `finish` возвращаются.
# 
# ## max_free_connects
# 
# Максимум соединений в пуле (по умолчанию 10, настраивается ключом `aion.aya.max_free_connects`). Когда пул полон, `finish` закрывает соединение.
# 
# ## in_transaction
# 
# Открытые транзакции по адресу текущего `Coro` (см. `coro_current`).
# 
# # SUBROUTINES
# 
# ## default_dsn ()
# 
# DSN по умолчанию для диалекта. В базовом классе — пустая строка; драйвер переопределяет (`MemAdapter` → `DBI:Mem:`).
# 
::done_testing; }; subtest 'default_dsn ()' => sub { 
local ($::_g0 = do {bless({}, 'Aion::Aya::Adapter::Iterator::DBI')->default_dsn}, $::_e0 = do {''}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, 'bless({}, \'Aion::Aya::Adapter::Iterator::DBI\')->default_dsn # -> \'\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# ## coro_current ()
# 
# Адрес текущего волокна `Coro` в виде строки (`pack 'J', refaddr $Coro::current`). По нему ведутся транзакции.
# 
::done_testing; }; subtest 'coro_current ()' => sub { 
local ($::_g0 = do {length bless({}, 'Aion::Aya::Adapter::Iterator::DBI')->coro_current}, $::_e0 = do {8}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, 'length bless({}, \'Aion::Aya::Adapter::Iterator::DBI\')->coro_current # -> 8' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# ## begin_transaction ($transaction)
# 
# Регистрирует транзакцию для текущего `Coro`. Если транзакция в этом волокне уже открыта — исключение `Transaction beginned!`.
# 
# ## commit ($transaction)
# 
# Фиксирует транзакцию: коммитит все её соединения и возвращает их в пул. Если транзакции нет — `Other transaction beginned. Commit failed!`.
# 
# ## rollback ($transaction)
# 
# Откатывает транзакцию аналогично `commit`.
# 
# ## connect ()
# 
# Выдаёт соединение: сначала ищет живое (`ping`) в `free_connects`, иначе создаёт `make_connect`. Если открыта транзакция, новое соединение добавляется в неё.
# 
::done_testing; }; subtest 'connect ()' => sub { 
use DBIExample;

my $dbh = $DBIExample::adapter->connect;

local ($::_g0 = do {ref $dbh}, $::_e0 = do {'DBI::db'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, 'ref $dbh # -> \'DBI::db\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# ## finish ($dbh)
# 
# Возвращает соединение в пул (или закрывает, если пул полон). Соединение, принадлежащее открытой транзакции, не трогается.
# 
::done_testing; }; subtest 'finish ($dbh)' => sub { 
use DBIExample;

$DBIExample::adapter->finish($DBIExample::dbh);

local ($::_g0 = do {scalar @{$DBIExample::adapter->free_connects}}, $::_e0 = do {1}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, 'scalar @{$DBIExample::adapter->free_connects} # -> 1' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# ## raw_iterator ($sql)
# 
# Порождает `Aion::Aya::Iterator` для готового SQL: `session => { sql => $sql }`. `next` отдаёт «сырые» строки (`HashRef`).
# 
::done_testing; }; subtest 'raw_iterator ($sql)' => sub { 
use DBIExample;

my $iterator = $DBIExample::adapter->raw_iterator('SELECT title FROM book');

local ($::_g0 = do {ref $iterator}, $::_e0 = do {'Aion::Aya::Iterator'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, 'ref $iterator # -> \'Aion::Aya::Iterator\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# ## iterator ($query)
# 
# Порождает `Aion::Aya::Iterator` для `Aion::Aya::Query`: `session => { query => $query }`. В `next` SQL получается из `transformator->transform`, а строки становятся объектами класса `$query->from` (или прокси-наследника).
# 
::done_testing; }; subtest 'iterator ($query)' => sub { 
use DBIExample;
use Aion::Aya::Query;

my $iterator = $DBIExample::adapter->iterator(Aion::Aya::Query->new(from => 'DBIExample::Book'));

local ($::_g0 = do {ref $iterator}, $::_e0 = do {'Aion::Aya::Iterator'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, 'ref $iterator # -> \'Aion::Aya::Iterator\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# ## next ($session)
# 
# Следующая строка из сессии.
# 
::done_testing; }; subtest 'next ($session)' => sub { 
use DBIExample;

my $iterator = $DBIExample::adapter->raw_iterator('SELECT title FROM book');
my $row = $iterator->next;

local ($::_g0 = do {$row->{title}}, $::_e0 = do {'Clarissa'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, '$row->{title} # -> \'Clarissa\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;
local ($::_g0 = do {$iterator->next}, $::_e0 = do {undef}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, '$iterator->next # -> undef' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# Логика:
# 
# 1. при первом вызове открывает соединение (`dbh`) и готовит запрос (`sth`), если их нет;
# 2. берёт строку через `fetchrow`;
# 3. если строка есть — для `sql` отдаёт хеш, для `query` — сущность;
# 4. если строк нет — закрывает `sth`, возвращает `dbh` в пул и `undef`; следующий вызов снова откроет соединение.
# 
# ## execute ($query)
# 
# Выполняет `insert`/`update`/`delete`: превращает запрос в SQL, берёт соединение, вызывает `do`, возвращает соединение в пул. Возвращает число затронутых строк (`int`).
# 
# ## do ($dbh, $sql)
# 
# Выполняет операцию на соединении (`$dbh->do($sql)`). Хук для наследников.
# 
# ## fetchrow ($sth)
# 
# Читает строку как хеш (`fetchrow_hashref`). Хук для наследников.
# 
# ## prepare ($dbh, $sql)
# 
# Готовит и запускает запрос, возвращает `sth`. Хук для наследников.
# 
# ## make_connect ()
# 
# Создаёт новое соединение через `DBI->connect` с `dsn`/`login`/`password`/`attr` и `RaiseError => 1, PrintError => 0`. Хук для наследников.
# 
::done_testing; }; subtest 'make_connect ()' => sub { 
use DBIExample;

my $dbh = $DBIExample::adapter->make_connect;

local ($::_g0 = do {ref $dbh}, $::_e0 = do {'DBI::db'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, 'ref $dbh # -> \'DBI::db\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# ## ping ($dbh)
# 
# Проверяет соединение (`$dbh->ping`) и включает `AutoCommit`. Хук для наследников.
# 
::done_testing; }; subtest 'ping ($dbh)' => sub { 
use DBIExample;

local ($::_g0 = do {$DBIExample::adapter->ping($DBIExample::dbh)}, $::_e0 = do {1}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, '$DBIExample::adapter->ping($DBIExample::dbh) # -> 1' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# # GOTCHAS
# 
# * **`new` не появляется сам.** Пакет — роль (`use Aion -role`), а роль `Aion` не ставит `new`. У `Aion::Aya::Adapter::Iterator::DBI` нет `new`, пока не вызван `Aion::initialize`, да и после этого он требует реализовать `next_val`. Кроме того, `next` в роли `Aion::Aya::Adapter` объявлен как `Hashref` (а не `HashRef`), поэтому `with` даёт `Signature mismatch`. В примерах объект создаётся через `bless`.
# * **Методы фич роли недоступны на `bless`-объекте.** `transformator` объявлен в роли `Aion::Aya::Adapter`, поэтому его геттер существует только у класса, собранного `Aion::initialize`. На `bless`-объекте вызывается напрямую `$self->{transformator}`; в примерах `transformator` не нужен, так как используется `raw_iterator`.
# * **`DBD::Mem` хранит данные в соединении.** Поэтому `connect` после `make_connect` создаёт **новое** соединение, и таблицы не видны. В примерах соединение кладётся в `free_connects`, чтобы `connect` вернул именно его. На реальной базе это не нужно.
# * **`MemAdapter` не поднимается.** `Aion::Aya::Adapter::MemAdapter->new` падает (`Requires subroutine iterator!`), поэтому в примерах адаптер создаётся `bless`.
# * **`next` одноразовый.** После `undef` сессия освобождена; следующий `next` начнёт запрос заново (если запрос воспроизводим), а не продолжит курсор.
# 
# # AUTHOR
# 
# Yaroslav O. Kosmina <dart@cpan.org>
# 
# # LICENSE
# 
# ⚖ **Perl5**
# 
# # COPYRIGHT
# 
# The Aion::Aya::Adapter::Iterator::DBI module is copyright © 2026 Yaroslav O. Kosmina. Rusland. All rights reserved.

	::done_testing;
};

::done_testing;
