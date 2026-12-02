# NAME

Aion::Aya::Model - метаданные модели Aya: таблица, поля, ключи и связи

# SYNOPSIS

Файл lib/Entity/Author.pm:
```perl
package Entity::Author;
use common::sense;
use aliased 'Entity::Book';

use Aion with => 'Aion::Aya';

# Authors
presents 'authors';

# The identifier
has id => (is => 'ro', isa => Nat, pk => 1, next => -identity);

# Name of the author
has name => (is => 'ro', isa => NonEmptyStr, col => 1, unique => 1);

# Gender of the author
has gender => (is => 'ro', isa => Enum['male', 'female'], col => 1, index => 1);

# Books who written the author
has books => (is => 'ro', isa => ArrayRef[Book], bk => -author);

# Books written in collaboration
has cobooks => (is => 'ro', isa => ArrayRef[Book], bk => -coauthors);

1;
```

Файл lib/Entity/Book.pm:
```perl
package Entity::Book;
use common::sense;
use aliased 'Entity::Author';

use Aion with => 'Aion::Aya';

# Books
presents 'books';

# The identifier
has id => (is => 'ro', isa => Nat, pk => 1, next => -identity);

# Name of a book
has title => (is => 'rw', isa => NonEmptyStr, col => 1, unique => 1);

# Author who written a book
has author => (is => 'rw', isa => Author, ref => -books);

# Co-authors who written a book with an author
has coauthors => (
	is => 'rw',
	isa => ArrayRef[Author],
	m2m => {table => -co_authors_books, ref => -cobooks});

1;
```

```perl
use aliased 'Entity::Author';

Aion::Aya::Model->get(Author)->next # => -identity
```

# DESCRIPTION

`Aion::Aya::Model` — метаданные модели: имя пакета (`pkg`), имя таблицы (`table`), поля (`field`) и описания ключей/связей. Один экземпляр модели создаётся аспектом `presents` и хранится в `%Aion::Aya::META`; далее остальные аспекты (`pk`, `col`, `ref`, `bk`, `unique`, `index`, …) дополняют его.

Через `get` во время работы получают модель по классу или объекту (таблица, имена колонок, ключи). Именно ею пользуются `QueryBuilder`, `Transform::SQL` и миграции.

Поле (`field`) — это запись о связи столбца: `{name, type, col, ref, table}`, где `type` — `col`, `ref`, `bk` или `m2m`, а `col` — описание SQL-колонки (`Aion::Aya::Table->OptionColumn`).

# FEATURES

## pkg

Класс модели Aya.

## next

Генератор следующего значения.

## field

Поля.

## table

Имя таблицы в базе.

## options

Опции таблицы в базе.

## primary_key

Первичный ключ.

## unique_keys

Уникальные ключи.

## index_keys

Индексы.

## foreign_keys

Внешние ключи.

## memory_key

Индексы в кеше: field => Key.

## fetch_key

Индексы для загрузки нескольких полей из базы, если затронут только один.

# SUBROUTINES

## get ($object)

Вернуть модель по классу или объекту.

```perl
my $model = Aion::Aya::Model->get(Author);

ref $model   # -> 'Aion::Aya::Model'
$model->pkg  # -> 'Entity::Author'
$model->table # -> 'authors'
```

## feature ($field)

Возвращает фичу по названию поля.

```perl
my $model = Aion::Aya::Model->new(pkg => Author, table => 'authors');

$model->feature('name')->{name} # -> 'name'
```

## cols ()

Возвращает имена полей, являющиеся col или ref.

```perl
use List::Util qw/first/;

my $model = Aion::Aya::Model->get(Author);
my @cols = $model->cols;

scalar(grep { $_ eq 'name' } @cols)   # -> 1
scalar(grep { $_ eq 'gender' } @cols) # -> 1
scalar(grep { $_ eq 'books' } @cols)  # -> 0
```

## col_name ($field)

Возвращает имя столбца по полю.

```perl
my $model = Aion::Aya::Model->get(Author);

$model->col_name('name')   # -> 'name'
$model->col_name('gender') # -> 'gender'
```

## get_ref ($cls, $feature)

Возвращает класс из типа фичи `Object[X]` или `Maybe[Object[X]]`.

```perl
use aliased 'Entity::Book';

my $model = Aion::Aya::Model->get(Author);
my $feature = $Aion::META{'Entity::Book'}{feature};

$model->get_ref($feature->{author})  # -> 'Entity::Author'
```

У `ArrayRef[Object[X]]` (bk-связь) используйте `get_bk`:

```perl
my $model = Aion::Aya::Model->get(Author);
my $feature = $Aion::META{'Entity::Author'}{feature};

$model->get_ref($feature->{books}) # @-> books with ref: isa maybe Object!
```

## get_bk ($cls, $feature)

Возвращает класс из типа фичи `ArrayRef[Object[X]]` (обратная ссылка `bk`).

```perl
my $model = Aion::Aya::Model->get(Author);
my $feature = $Aion::META{'Entity::Author'}{feature};

$model->get_bk($feature->{books}) # -> 'Entity::Book'
```

## add_primary_key ($fields, $options)

Добавляет первичный ключ (один раз; повторно — `Primary key is already installed!`). По умолчанию `options` — пустой массив.

```perl
my $model = Aion::Aya::Model->new(pkg => 'Pkg', table => 't');

$model->add_primary_key(['id'], []);

join(',', @{$model->primary_key->{fields}}) # -> 'id'

$model->add_primary_key(['id'], []) # @-> Primary key is already installed!
```

## add_unique_key ($name, $fields, $options)

Добавляет уникальный ключ в `unique_keys`.

```perl
my $model = Aion::Aya::Model->new(pkg => 'Pkg', table => 't');

$model->add_unique_key('unq', ['a'], []);

$model->unique_keys->[0]{name} # -> 'unq'
```

## add_index_key ($name, $fields, $options)

Добавляет обычный индекс в `index_keys`.

```perl
my $model = Aion::Aya::Model->new(pkg => 'Pkg', table => 't');

$model->add_index_key('idx', ['b'], []);

$model->index_keys->[0]{name} # -> 'idx'
```

## add_foreign_key ($name, $to_class, $fields, $to_fields, $options)

Добавляет внешний ключ в `foreign_keys`.

```perl
my $model = Aion::Aya::Model->new(pkg => 'Pkg', table => 't');

$model->add_foreign_key('fk', 'Other', ['o_id'], ['id'], []);

$model->foreign_keys->[0]{to_class} # -> 'Other'
```

## add_memory_key ($key_format, $fields, $options)

Добавляет ключ кеша: поля из `$fields` загружаются вместе по формату `$key_format` (`{*}` — таблица, `{field}` — значение поля). Одно поле не может входить в два `memory_key`.

```perl
my $model = Aion::Aya::Model->new(pkg => 'Pkg', table => 't');

$model->add_memory_key('{*}-{id}', ['id'], []);

join(',', keys %{$model->memory_key}) # -> 'id'
```

## add_fetch_key ($fields)

Добавляет ключ извлечения: когда запрошено одно из `$fields`, из базы тянутся все поля ключа.

```perl
my $model = Aion::Aya::Model->new(pkg => 'Pkg', table => 't');

$model->add_fetch_key(['x', 'y']);

join(',', sort keys %{$model->fetch_key}) # -> 'x,y'
```

## make_column_feature ($cls, $feature)

Добавляет к фиче `col`/`ref` ленивую загрузку: чтение дергает `_appearance->fetch`, запись — `_appearance->store`, очистка — `_appearance->clear`. `_appearance` поставлен в роли `Aion::Aya` с `eon => 1`, поэтому доступен и без явной передачи.

# SUBTYPES

## Key

Ключ таблицы (`unique_keys`/`index_keys`): имя, список полей и опции.

## Field

Описание поля модели: имя, тип связи (`col`, `ref`, `bk`, `m2m`), описание колонки (`col`), ссылка (`ref`) и промежуточная таблица (`table`).

## Table

Описание промежуточной таблицы связи m2m: левый и правый столбцы (`left_col`/`right_col`) и опции.

## FetchKey

Список полей, которые извлекаются из базы вместе (ключ группы).

## MemoryKey

Ключ кеша: формат названия (`key`) и набор полей (`fields`), которые хранятся вместе.

## PrimaryKey

Первичный ключ: список полей и опции.

## ForeignKey

Внешний ключ: имя, класс назначения (`to_class`), поля и поля назначения (`fields`/`to_fields`), опции.

# AUTHOR

Yaroslav O. Kosmina <dart@cpan.org>

# LICENSE

⚖ **Perl5**

# COPYRIGHT

The Aion::Aya::Model module is copyright © 2026 Yaroslav O. Kosmina. Rusland. All rights reserved.
