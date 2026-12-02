use common::sense; use open qw/:std :utf8/;  use Carp qw//; use Cwd qw//; use File::Basename qw//; use File::Find qw//; use File::Slurper qw//; use File::Spec qw//; use File::Path qw//; use Scalar::Util qw//;  use Test::More 0.98;  BEGIN { 	$SIG{__DIE__} = sub { 		my ($msg) = @_; 		if(ref $msg) { 			$msg->{STACKTRACE} = Carp::longmess "?" if "HASH" eq Scalar::Util::reftype $msg; 			die $msg; 		} else { 			die Carp::longmess defined($msg)? $msg: "undef" 		} 	}; 	 	my $t = File::Slurper::read_text(__FILE__); 	 	my @dirs = File::Spec->splitdir(File::Basename::dirname(Cwd::abs_path(__FILE__))); 	my $project_dir = File::Spec->catfile(@dirs[0..$#dirs-3]); 	my $project_name = $dirs[$#dirs-3]; 	my @test_dirs = @dirs[$#dirs-3+2 .. $#dirs];  	$ENV{TMPDIR} = $ENV{LIVEMAN_TMPDIR} if exists $ENV{LIVEMAN_TMPDIR};  	my $dir_for_tests = File::Spec->catfile(File::Spec->tmpdir, ".liveman", $project_name, join("!", @test_dirs, File::Basename::basename(__FILE__))); 	 	File::Find::find(sub { chmod 0700, $_ if !/^\.{1,2}\z/ }, $dir_for_tests), File::Path::rmtree($dir_for_tests) if -e $dir_for_tests; 	File::Path::mkpath($dir_for_tests); 	 	chdir $dir_for_tests or die "chdir $dir_for_tests: $!"; 	 	push @INC, "$project_dir/lib", "lib"; 	 	$ENV{PROJECT_DIR} = $project_dir; 	$ENV{DIR_FOR_TESTS} = $dir_for_tests; 	 	while($t =~ /^#\@> (.*)\n((#>> .*\n)*)#\@< EOF\n/gm) { 		my ($file, $code) = ($1, $2); 		$code =~ s/^#>> //mg; 		File::Path::mkpath(File::Basename::dirname($file)); 		File::Slurper::write_text($file, $code); 	} }   use String::Diff qw//; use Data::Dumper qw//; use Term::ANSIColor qw//;  my $white = Term::ANSIColor::color('BRIGHT_WHITE'); my $red = Term::ANSIColor::color('BRIGHT_RED'); my $green = Term::ANSIColor::color('BRIGHT_GREEN'); my $reset = Term::ANSIColor::color('RESET'); my @diff = ( 	remove_open => "$white\[$red", 	remove_close => "$white]$reset", 	append_open => "$white\{$green", 	append_close => "$white}$reset", );  sub _string_diff { 	my ($got, $expected, $chunk) = @_; 	$got = substr($got, 0, length $expected) if $chunk == 1; 	$got = substr($got, -length $expected) if $chunk == -1; 	String::Diff::diff_merge($got, $expected, @diff) }  sub _struct_diff { 	my ($got, $expected) = @_; 	String::Diff::diff_merge( 		Data::Dumper->new([$got], ['diff'])->Indent(0)->Useqq(1)->Dump, 		Data::Dumper->new([$expected], ['diff'])->Indent(0)->Useqq(1)->Dump, 		@diff 	) }  # # NAME
# 
# Aion::Aya::Model - метаданные модели Aya: таблица, поля, ключи и связи
# 
# # SYNOPSIS
# 
# Файл lib/Entity/Author.pm:
#@> lib/Entity/Author.pm
#>> package Entity::Author;
#>> use common::sense;
#>> use aliased 'Entity::Book';
#>> 
#>> use Aion with => 'Aion::Aya';
#>> 
#>> # Authors
#>> presents 'authors';
#>> 
#>> # The identifier
#>> has id => (is => 'ro', isa => Nat, pk => 1, next => -identity);
#>> 
#>> # Name of the author
#>> has name => (is => 'ro', isa => NonEmptyStr, col => 1, unique => 1);
#>> 
#>> # Gender of the author
#>> has gender => (is => 'ro', isa => Enum['male', 'female'], col => 1, index => 1);
#>> 
#>> # Books who written the author
#>> has books => (is => 'ro', isa => ArrayRef[Book], bk => -author);
#>> 
#>> # Books written in collaboration
#>> has cobooks => (is => 'ro', isa => ArrayRef[Book], bk => -coauthors);
#>> 
#>> 1;
#@< EOF
# 
# Файл lib/Entity/Book.pm:
#@> lib/Entity/Book.pm
#>> package Entity::Book;
#>> use common::sense;
#>> use aliased 'Entity::Author';
#>> 
#>> use Aion with => 'Aion::Aya';
#>> 
#>> # Books
#>> presents 'books';
#>> 
#>> # The identifier
#>> has id => (is => 'ro', isa => Nat, pk => 1, next => -identity);
#>> 
#>> # Name of a book
#>> has title => (is => 'rw', isa => NonEmptyStr, col => 1, unique => 1);
#>> 
#>> # Author who written a book
#>> has author => (is => 'rw', isa => Author, ref => -books);
#>> 
#>> # Co-authors who written a book with an author
#>> has coauthors => (
#>> 	is => 'rw',
#>> 	isa => ArrayRef[Author],
#>> 	m2m => {table => -co_authors_books, ref => -cobooks});
#>> 
#>> 1;
#@< EOF
# 
subtest 'SYNOPSIS' => sub { 
use aliased 'Entity::Author';

local ($::_g0 = do {Aion::Aya::Model->get(Author)->next}, $::_e0 = "-identity"); ::ok $::_g0 eq $::_e0, 'Aion::Aya::Model->get(Author)->next # => -identity' or ::diag ::_string_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# # DESCRIPTION
# 
# `Aion::Aya::Model` — метаданные модели: имя пакета (`pkg`), имя таблицы (`table`), поля (`field`) и описания ключей/связей. Один экземпляр модели создаётся аспектом `presents` и хранится в `%Aion::Aya::META`; далее остальные аспекты (`pk`, `col`, `ref`, `bk`, `unique`, `index`, …) дополняют его.
# 
# Через `get` во время работы получают модель по классу или объекту (таблица, имена колонок, ключи). Именно ею пользуются `QueryBuilder`, `Transform::SQL` и миграции.
# 
# Поле (`field`) — это запись о связи столбца: `{name, type, col, ref, table}`, где `type` — `col`, `ref`, `bk` или `m2m`, а `col` — описание SQL-колонки (`Aion::Aya::Table->OptionColumn`).
# 
# # FEATURES
# 
# ## pkg
# 
# Класс модели Aya.
# 
# ## next
# 
# Генератор следующего значения.
# 
# ## field
# 
# Поля.
# 
# ## table
# 
# Имя таблицы в базе.
# 
# ## options
# 
# Опции таблицы в базе.
# 
# ## primary_key
# 
# Первичный ключ.
# 
# ## unique_keys
# 
# Уникальные ключи.
# 
# ## index_keys
# 
# Индексы.
# 
# ## foreign_keys
# 
# Внешние ключи.
# 
# ## memory_key
# 
# Индексы в кеше: field => Key.
# 
# ## fetch_key
# 
# Индексы для загрузки нескольких полей из базы, если затронут только один.
# 
# # SUBROUTINES
# 
# ## get ($object)
# 
# Вернуть модель по классу или объекту.
# 
::done_testing; }; subtest 'get ($object)' => sub { 
my $model = Aion::Aya::Model->get(Author);

local ($::_g0 = do {ref $model}, $::_e0 = do {'Aion::Aya::Model'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, 'ref $model   # -> \'Aion::Aya::Model\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;
local ($::_g0 = do {$model->pkg}, $::_e0 = do {'Entity::Author'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, '$model->pkg  # -> \'Entity::Author\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;
local ($::_g0 = do {$model->table}, $::_e0 = do {'authors'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, '$model->table # -> \'authors\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# ## feature ($field)
# 
# Возвращает фичу по названию поля.
# 
::done_testing; }; subtest 'feature ($field)' => sub { 
my $model = Aion::Aya::Model->new(pkg => Author, table => 'authors');

local ($::_g0 = do {$model->feature('name')->{name}}, $::_e0 = do {'name'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, '$model->feature(\'name\')->{name} # -> \'name\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# ## cols ()
# 
# Возвращает имена полей, являющиеся col или ref.
# 
::done_testing; }; subtest 'cols ()' => sub { 
use List::Util qw/first/;

my $model = Aion::Aya::Model->get(Author);
my @cols = $model->cols;

local ($::_g0 = do {scalar(grep { $_ eq 'name' } @cols)}, $::_e0 = do {1}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, 'scalar(grep { $_ eq \'name\' } @cols)   # -> 1' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;
local ($::_g0 = do {scalar(grep { $_ eq 'gender' } @cols)}, $::_e0 = do {1}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, 'scalar(grep { $_ eq \'gender\' } @cols) # -> 1' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;
local ($::_g0 = do {scalar(grep { $_ eq 'books' } @cols)}, $::_e0 = do {0}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, 'scalar(grep { $_ eq \'books\' } @cols)  # -> 0' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# ## col_name ($field)
# 
# Возвращает имя столбца по полю.
# 
::done_testing; }; subtest 'col_name ($field)' => sub { 
my $model = Aion::Aya::Model->get(Author);

local ($::_g0 = do {$model->col_name('name')}, $::_e0 = do {'name'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, '$model->col_name(\'name\')   # -> \'name\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;
local ($::_g0 = do {$model->col_name('gender')}, $::_e0 = do {'gender'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, '$model->col_name(\'gender\') # -> \'gender\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# ## get_ref ($cls, $feature)
# 
# Возвращает класс из типа фичи `Object[X]` или `Maybe[Object[X]]`.
# 
::done_testing; }; subtest 'get_ref ($cls, $feature)' => sub { 
use aliased 'Entity::Book';

my $model = Aion::Aya::Model->get(Author);
my $feature = $Aion::META{'Entity::Book'}{feature};

local ($::_g0 = do {$model->get_ref($feature->{author})}, $::_e0 = do {'Entity::Author'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, '$model->get_ref($feature->{author})  # -> \'Entity::Author\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# У `ArrayRef[Object[X]]` (bk-связь) используйте `get_bk`:
# 

my $model = Aion::Aya::Model->get(Author);
my $feature = $Aion::META{'Entity::Author'}{feature};

eval {$model->get_ref($feature->{books})}; local ($::_g0 = $@, $::_e0 = 'books with ref: isa maybe Object!'); ok defined($::_g0) && $::_g0 =~ /^${\quotemeta $::_e0}/, '$model->get_ref($feature->{books}) # @-> books with ref: isa maybe Object!' or ::diag ::_string_diff($::_g0, $::_e0, 1); undef $::_g0; undef $::_e0;

# 
# ## get_bk ($cls, $feature)
# 
# Возвращает класс из типа фичи `ArrayRef[Object[X]]` (обратная ссылка `bk`).
# 
::done_testing; }; subtest 'get_bk ($cls, $feature)' => sub { 
my $model = Aion::Aya::Model->get(Author);
my $feature = $Aion::META{'Entity::Author'}{feature};

local ($::_g0 = do {$model->get_bk($feature->{books})}, $::_e0 = do {'Entity::Book'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, '$model->get_bk($feature->{books}) # -> \'Entity::Book\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# ## add_primary_key ($fields, $options)
# 
# Добавляет первичный ключ (один раз; повторно — `Primary key is already installed!`). По умолчанию `options` — пустой массив.
# 
::done_testing; }; subtest 'add_primary_key ($fields, $options)' => sub { 
my $model = Aion::Aya::Model->new(pkg => 'Pkg', table => 't');

$model->add_primary_key(['id'], []);

local ($::_g0 = do {join(',', @{$model->primary_key->{fields}})}, $::_e0 = do {'id'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, 'join(\',\', @{$model->primary_key->{fields}}) # -> \'id\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

eval {$model->add_primary_key(['id'], [])}; local ($::_g0 = $@, $::_e0 = 'Primary key is already installed!'); ok defined($::_g0) && $::_g0 =~ /^${\quotemeta $::_e0}/, '$model->add_primary_key([\'id\'], []) # @-> Primary key is already installed!' or ::diag ::_string_diff($::_g0, $::_e0, 1); undef $::_g0; undef $::_e0;

# 
# ## add_unique_key ($name, $fields, $options)
# 
# Добавляет уникальный ключ в `unique_keys`.
# 
::done_testing; }; subtest 'add_unique_key ($name, $fields, $options)' => sub { 
my $model = Aion::Aya::Model->new(pkg => 'Pkg', table => 't');

$model->add_unique_key('unq', ['a'], []);

local ($::_g0 = do {$model->unique_keys->[0]{name}}, $::_e0 = do {'unq'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, '$model->unique_keys->[0]{name} # -> \'unq\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# ## add_index_key ($name, $fields, $options)
# 
# Добавляет обычный индекс в `index_keys`.
# 
::done_testing; }; subtest 'add_index_key ($name, $fields, $options)' => sub { 
my $model = Aion::Aya::Model->new(pkg => 'Pkg', table => 't');

$model->add_index_key('idx', ['b'], []);

local ($::_g0 = do {$model->index_keys->[0]{name}}, $::_e0 = do {'idx'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, '$model->index_keys->[0]{name} # -> \'idx\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# ## add_foreign_key ($name, $to_class, $fields, $to_fields, $options)
# 
# Добавляет внешний ключ в `foreign_keys`.
# 
::done_testing; }; subtest 'add_foreign_key ($name, $to_class, $fields, $to_fields, $options)' => sub { 
my $model = Aion::Aya::Model->new(pkg => 'Pkg', table => 't');

$model->add_foreign_key('fk', 'Other', ['o_id'], ['id'], []);

local ($::_g0 = do {$model->foreign_keys->[0]{to_class}}, $::_e0 = do {'Other'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, '$model->foreign_keys->[0]{to_class} # -> \'Other\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# ## add_memory_key ($key_format, $fields, $options)
# 
# Добавляет ключ кеша: поля из `$fields` загружаются вместе по формату `$key_format` (`{*}` — таблица, `{field}` — значение поля). Одно поле не может входить в два `memory_key`.
# 
::done_testing; }; subtest 'add_memory_key ($key_format, $fields, $options)' => sub { 
my $model = Aion::Aya::Model->new(pkg => 'Pkg', table => 't');

$model->add_memory_key('{*}-{id}', ['id'], []);

local ($::_g0 = do {join(',', keys %{$model->memory_key})}, $::_e0 = do {'id'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, 'join(\',\', keys %{$model->memory_key}) # -> \'id\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# ## add_fetch_key ($fields)
# 
# Добавляет ключ извлечения: когда запрошено одно из `$fields`, из базы тянутся все поля ключа.
# 
::done_testing; }; subtest 'add_fetch_key ($fields)' => sub { 
my $model = Aion::Aya::Model->new(pkg => 'Pkg', table => 't');

$model->add_fetch_key(['x', 'y']);

local ($::_g0 = do {join(',', sort keys %{$model->fetch_key})}, $::_e0 = do {'x,y'}); ::ok defined($::_g0) == defined($::_e0) && $::_g0 eq $::_e0, 'join(\',\', sort keys %{$model->fetch_key}) # -> \'x,y\'' or ::diag ::_struct_diff($::_g0, $::_e0); undef $::_g0; undef $::_e0;

# 
# ## make_column_feature ($cls, $feature)
# 
# Добавляет к фиче `col`/`ref` ленивую загрузку: чтение дергает `_appearance->fetch`, запись — `_appearance->store`, очистка — `_appearance->clear`. `_appearance` поставлен в роли `Aion::Aya` с `eon => 1`, поэтому доступен и без явной передачи.
# 
# # SUBTYPES
# 
# ## Key
# 
# Ключ таблицы (`unique_keys`/`index_keys`): имя, список полей и опции.
# 
# ## Field
# 
# Описание поля модели: имя, тип связи (`col`, `ref`, `bk`, `m2m`), описание колонки (`col`), ссылка (`ref`) и промежуточная таблица (`table`).
# 
# ## Table
# 
# Описание промежуточной таблицы связи m2m: левый и правый столбцы (`left_col`/`right_col`) и опции.
# 
# ## FetchKey
# 
# Список полей, которые извлекаются из базы вместе (ключ группы).
# 
# ## MemoryKey
# 
# Ключ кеша: формат названия (`key`) и набор полей (`fields`), которые хранятся вместе.
# 
# ## PrimaryKey
# 
# Первичный ключ: список полей и опции.
# 
# ## ForeignKey
# 
# Внешний ключ: имя, класс назначения (`to_class`), поля и поля назначения (`fields`/`to_fields`), опции.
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
# The Aion::Aya::Model module is copyright © 2026 Yaroslav O. Kosmina. Rusland. All rights reserved.

	::done_testing;
};

::done_testing;
