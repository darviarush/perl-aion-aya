package Aion::Aya::Model;
# Модель описывающая объект реляции в ORM

use common::sense;

use Aion::Aya::Table;

use Aion;

BEGIN {
	*Id = \&Aion::Aya::Table::Id;

	subtype 'Od', as StrMatch[qr/^-?[a-z_]\w*/ai];

	subtype 'PrimaryKey', as Dict[
		fields => ArrayRef[&Id],
		options => Option[ArrayRef[Str]],
	];

	subtype 'Key', as Dict[
		name => &Id,
		fields => ArrayRef[&Id],
		options => Option[ArrayRef[Str]],
	];

	subtype 'ForeignKey', as Dict[
		name => &Id,
		to_class => PackageName,
		fields => ArrayRef[&Id],
		to_fields => ArrayRef[&Id],
		options => Option[ArrayRef[Str]],
	];

	subtype 'MemoryKey', as Dict[
		key => Str,
		fields => ArrayRef[&Id],
	];

	subtype 'FetchKey', as Dict[
		fields => ArrayRef[&Id],
	];

	# Промежуточная таблица для m2m
	my $m2mTable = Dict[
		table => Option[&Id],
		ref => Option[Aion::Aya::Table->OptionColumn],
		bk => Option[Aion::Aya::Table->OptionColumn],
		options => Option[ArrayRef[Str]],
	];
	
	subtype 'Field', as Dict[
		name => &Id,
		type => Enum[qw/col ref bk m2m/],
		col => Option[Aion::Aya::Table->OptionColumn], # столбец есть у col и ref. Описание его в column
		ref => Option[Tuple[PackageName, &Id, Maybe[&Id]]], # ссылка на другую модель. Используется ref, bk и m2m
		table => Option[$m2mTable], # для m2m связей – ссылка на промежуточную таблицу
	];
}

# Класс модели Aya
has pkg => (is => 'ro+', isa => PackageName);

# Генератор следующего значения
has next => (is => 'rw', isa => Undef|Object|Enum[qw/ -identity /]);

# Поля
has field => (is => 'ro', isa => HashRef[Field], default => sub {+{}});

# Имя таблицы в базе
has table => (is => 'ro+', isa => &Id);

# Опции таблицы в базе
has options => (is => 'ro', isa => Undef|Str|ArrayLike|HashLike);

# Первичный ключ
has primary_key => (is => 'rw', isa => PrimaryKey);

# Уникальные ключи
has unique_keys => (is => 'ro', isa => ArrayRef[Key], lazy => 0, default => sub {+[]});

# Индексы
has index_keys => (is => 'ro', isa => ArrayRef[Key], lazy => 0, default => sub {+[]});

# Внешние ключи
has foreign_keys => (is => 'ro', isa => ArrayRef[ForeignKey], lazy => 0, default => sub {+[]});

# Индексы в кеше: field => Key
has memory_key => (is => 'ro', isa => HashRef[MemoryKey], lazy => 0, default => sub {+{}});

# Индексы для загрузки нескольких полей из базы, если затронут только один
has fetch_key => (is => 'ro', isa => HashRef[FetchKey], lazy => 0, default => sub {+{}});

# Вернуть модель по классу или объекту
sub get {
	my ($self, $object) = @_;
	my $pkg = ref $object || $object;
	$Aion::Aya::META{$pkg} // die "Not model from $pkg"
}

# Возвращает фичу по названию поля 
sub feature {
	my ($self, $field) = @_;
	$Aion::META{$self->{pkg}}{feature}{$field} // die "Not $field!"
}

# Возвращает имена полей, являющиеся col или ref
sub cols {
	my ($self) = @_;
	my $feature = $Aion::META{$self->{pkg}}{feature};
	grep { exists $feature->{$_}{opt}{col} || exists $feature->{$_}{opt}{ref} } keys %$feature;
}

# Возвращает имя столбца по полю
sub col_name {
	my ($self, $field) = @_;

	my $fld = $self->{field}{$field};
	
	$fld && $fld->{col}	&& $fld->{col}{name} or die "$field have'nt column!";
}

# Возвращает класс из типа фичи Object[X] или Maybe[Object[X]]
sub get_ref {
	my ($cls, $feature) = @_;
	
	my $isa = $feature->{isa}{name} eq 'Maybe'? $feature->{isa}{args}[0]: $feature->{isa};

	die "$feature->{name} with ref: isa maybe Object!" unless $isa->{name} eq 'Object';

	$isa->{args}[0]
}

# Возвращает класс из типа фичи ArrayRef[Object[X]]
sub get_bk {
	my ($cls, $feature) = @_;
	
	my $isa = $feature->{isa}{name} eq 'ArrayRef'? $feature->{isa}{args}[0]: $feature->{isa};

	die "$feature->{name} with bk: isa maybe Object!" unless $isa->{name} eq 'Object';

	$isa->{args}[0]
}

# Добавляет основной ключ
sub add_primary_key {
	my ($self, $fields, $options) = @_;

	die "Primary key is already installed!" if exists $self->{primary_key};
	$self->primary_key({fields => $fields, $options? (options => $options): ()});
	
	$self
}

# Добавляет уникальный ключ
sub add_unique_key {
	my ($self, $name, $fields, $options) = @_;

	my $key = {name => $name, fields => $fields, $options? (options => $options): ()};
	Key->validate($key, "unique_key $name");
	push @{$self->{unique_keys}}, $key;
	
	$self
}

# Добавляет мультипликативный ключ
sub add_index_key {
	my ($self, $name, $fields, $options) = @_;

	my $key = {name => $name, fields => $fields, $options? (options => $options): ()};
	Key->validate($key, "index_key $name");
	push @{$self->{index_keys}}, $key;
	
	$self
}

# Добавляет мультипликативный ключ
sub add_foreign_key {
	my ($self, $name, $to_class, $fields, $to_fields, $options) = @_;

	my $key = {name => $name, to_class => $to_class, fields => $fields, to_fields => $to_fields, $options? (options => $options): ()};
	ForeignKey->validate($key, "foreign_key $name");
	push @{$self->{foreign_keys}}, $key;
	
	$self
}

# Добавляет памятный ключ
sub add_memory_key {
	my ($self, $key_format, $fields, $options) = @_;

	my $key = {key => $key_format, fields => $fields};
	MemoryKey->validate($key, "memory_key $key_format");
	for my $field (@$fields) {
		die "$key_format and $self->{memory_key}{$field}{key} memory_keys use one field $field!" if exists $self->{memory_key}{$field};
		$self->{memory_key}{$field} = $key;
	}
	
	$self
}

# Добавляет ключ извлечения связанных столбцов
sub add_fetch_key {
	my ($self, $fields) = @_;

	my $name = join "-", @$fields;
	my $key = {fields => $fields};
	FetchKey->validate($key, "fetch_key");
	for my $field (@$fields) {
		die "$name and @{$self->{fetch_key}{$field}{fields}} fetch_keys use one field $field!" if exists $self->{fetch_key}{$field};
		$self->{fetch_key}{$field} = $key;
	}
	
	$self
}

# Создаёт триггеры на фиче
sub make_column_feature {
	my ($cls, $feature) = @_;
	my $name = $feature->{name};
	$feature->construct
		->add_access("\$self->_appearance->fetch(\$self, '$name') unless exists \$self->{$name};")
		->add_trigger("\$self->_appearance->store(\$self, '$name');")
		->add_cleaner("\$self->_appearance->clear(\$self, '$name');")
	;
}

1;

__END__

=encoding utf-8

=head1 NAME

Aion::Aya::Model - метаданные модели Aya: таблица, поля, ключи и связи

=head1 SYNOPSIS

Файл lib/Entity/Author.pm:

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

Файл lib/Entity/Book.pm:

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



	use aliased 'Entity::Author';
	
	Aion::Aya::Model->get(Author)->next # => -identity

=head1 DESCRIPTION

C<Aion::Aya::Model> — метаданные модели: имя пакета (C<pkg>), имя таблицы (C<table>), поля (C<field>) и описания ключей/связей. Один экземпляр модели создаётся аспектом C<presents> и хранится в C<%Aion::Aya::META>; далее остальные аспекты (C<pk>, C<col>, C<ref>, C<bk>, C<unique>, C<index>, …) дополняют его.

Через C<get> во время работы получают модель по классу или объекту (таблица, имена колонок, ключи). Именно ею пользуются C<QueryBuilder>, C<Transform::SQL> и миграции.

Поле (C<field>) — это запись о связи столбца: C<{name, type, col, ref, table}>, где C<type> — C<col>, C<ref>, C<bk> или C<m2m>, а C<col> — описание SQL-колонки (C<< Aion::Aya::Table-E<gt>OptionColumn >>).

=head1 FEATURES

=head2 pkg

Класс модели Aya.

=head2 next

Генератор следующего значения.

=head2 field

Поля.

=head2 table

Имя таблицы в базе.

=head2 options

Опции таблицы в базе.

=head2 primary_key

Первичный ключ.

=head2 unique_keys

Уникальные ключи.

=head2 index_keys

Индексы.

=head2 foreign_keys

Внешние ключи.

=head2 memory_key

Индексы в кеше: field => Key.

=head2 fetch_key

Индексы для загрузки нескольких полей из базы, если затронут только один.

=head1 SUBROUTINES

=head2 get ($object)

Вернуть модель по классу или объекту.

	my $model = Aion::Aya::Model->get(Author);
	
	ref $model   # -> 'Aion::Aya::Model'
	$model->pkg  # -> 'Entity::Author'
	$model->table # -> 'authors'

=head2 feature ($field)

Возвращает фичу по названию поля.

	my $model = Aion::Aya::Model->new(pkg => Author, table => 'authors');
	
	$model->feature('name')->{name} # -> 'name'

=head2 cols ()

Возвращает имена полей, являющиеся col или ref.

	use List::Util qw/first/;
	
	my $model = Aion::Aya::Model->get(Author);
	my @cols = $model->cols;
	
	scalar(grep { $_ eq 'name' } @cols)   # -> 1
	scalar(grep { $_ eq 'gender' } @cols) # -> 1
	scalar(grep { $_ eq 'books' } @cols)  # -> 0

=head2 col_name ($field)

Возвращает имя столбца по полю.

	my $model = Aion::Aya::Model->get(Author);
	
	$model->col_name('name')   # -> 'name'
	$model->col_name('gender') # -> 'gender'

=head2 get_ref ($cls, $feature)

Возвращает класс из типа фичи C<Object[X]> или C<Maybe[Object[X]]>.

	use aliased 'Entity::Book';
	
	my $model = Aion::Aya::Model->get(Author);
	my $feature = $Aion::META{'Entity::Book'}{feature};
	
	$model->get_ref($feature->{author})  # -> 'Entity::Author'

У C<ArrayRef[Object[X]]> (bk-связь) используйте C<get_bk>:

	my $model = Aion::Aya::Model->get(Author);
	my $feature = $Aion::META{'Entity::Author'}{feature};
	
	$model->get_ref($feature->{books}) # @-> books with ref: isa maybe Object!

=head2 get_bk ($cls, $feature)

Возвращает класс из типа фичи C<ArrayRef[Object[X]]> (обратная ссылка C<bk>).

	my $model = Aion::Aya::Model->get(Author);
	my $feature = $Aion::META{'Entity::Author'}{feature};
	
	$model->get_bk($feature->{books}) # -> 'Entity::Book'

=head2 add_primary_key ($fields, $options)

Добавляет первичный ключ (один раз; повторно — C<Primary key is already installed!>). По умолчанию C<options> — пустой массив.

	my $model = Aion::Aya::Model->new(pkg => 'Pkg', table => 't');
	
	$model->add_primary_key(['id'], []);
	
	join(',', @{$model->primary_key->{fields}}) # -> 'id'
	
	$model->add_primary_key(['id'], []) # @-> Primary key is already installed!

=head2 add_unique_key ($name, $fields, $options)

Добавляет уникальный ключ в C<unique_keys>.

	my $model = Aion::Aya::Model->new(pkg => 'Pkg', table => 't');
	
	$model->add_unique_key('unq', ['a'], []);
	
	$model->unique_keys->[0]{name} # -> 'unq'

=head2 add_index_key ($name, $fields, $options)

Добавляет обычный индекс в C<index_keys>.

	my $model = Aion::Aya::Model->new(pkg => 'Pkg', table => 't');
	
	$model->add_index_key('idx', ['b'], []);
	
	$model->index_keys->[0]{name} # -> 'idx'

=head2 add_foreign_key ($name, $to_class, $fields, $to_fields, $options)

Добавляет внешний ключ в C<foreign_keys>.

	my $model = Aion::Aya::Model->new(pkg => 'Pkg', table => 't');
	
	$model->add_foreign_key('fk', 'Other', ['o_id'], ['id'], []);
	
	$model->foreign_keys->[0]{to_class} # -> 'Other'

=head2 add_memory_key ($key_format, $fields, $options)

Добавляет ключ кеша: поля из C<$fields> загружаются вместе по формату C<$key_format> (C<{*}> — таблица, C<{field}> — значение поля). Одно поле не может входить в два C<memory_key>.

	my $model = Aion::Aya::Model->new(pkg => 'Pkg', table => 't');
	
	$model->add_memory_key('{*}-{id}', ['id'], []);
	
	join(',', keys %{$model->memory_key}) # -> 'id'

=head2 add_fetch_key ($fields)

Добавляет ключ извлечения: когда запрошено одно из C<$fields>, из базы тянутся все поля ключа.

	my $model = Aion::Aya::Model->new(pkg => 'Pkg', table => 't');
	
	$model->add_fetch_key(['x', 'y']);
	
	join(',', sort keys %{$model->fetch_key}) # -> 'x,y'

=head2 make_column_feature ($cls, $feature)

Добавляет к фиче C<col>/C<ref> ленивую загрузку: чтение дергает C<< _appearance-E<gt>fetch >>, запись — C<< _appearance-E<gt>store >>, очистка — C<< _appearance-E<gt>clear >>. C<_appearance> поставлен в роли C<Aion::Aya> с C<< eon =E<gt> 1 >>, поэтому доступен и без явной передачи.

=head1 SUBTYPES

=head2 Key

Ключ таблицы (C<unique_keys>/C<index_keys>): имя, список полей и опции.

=head2 Field

Описание поля модели: имя, тип связи (C<col>, C<ref>, C<bk>, C<m2m>), описание колонки (C<col>), ссылка (C<ref>) и промежуточная таблица (C<table>).

=head2 Table

Описание промежуточной таблицы связи m2m: левый и правый столбцы (C<left_col>/C<right_col>) и опции.

=head2 FetchKey

Список полей, которые извлекаются из базы вместе (ключ группы).

=head2 MemoryKey

Ключ кеша: формат названия (C<key>) и набор полей (C<fields>), которые хранятся вместе.

=head2 PrimaryKey

Первичный ключ: список полей и опции.

=head2 ForeignKey

Внешний ключ: имя, класс назначения (C<to_class>), поля и поля назначения (C<fields>/C<to_fields>), опции.

=head1 AUTHOR

Yaroslav O. Kosmina L<mailto:dart@cpan.org>

=head1 LICENSE

⚖ B<Perl5>

=head1 COPYRIGHT

The Aion::Aya::Model module is copyright © 2026 Yaroslav O. Kosmina. Rusland. All rights reserved.
