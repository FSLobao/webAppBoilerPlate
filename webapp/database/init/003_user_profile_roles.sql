-- Add organizational profile fields and a normalized many-to-many role model.
-- Target: PostgreSQL 18, database db_webapp, after 002_api_role.sql.
-- Prerequisites: webapp.TB_USUARIO and role webapp_api already exist.
-- Execution: once by the postgres image on an empty volume, or once with psql
-- as webapp_owner against an existing deployment.
-- Transaction: the whole migration runs in one transaction.
-- Side effects: adds two optional user columns, creates the role and association
-- tables, and grants the API role access to the new tables.
-- Rollback: restore a pre-migration database backup; populated role associations
-- cannot be removed losslessly.

BEGIN;

ALTER TABLE webapp.TB_USUARIO
    ADD COLUMN NO_FUNCAO_CARGO text,
    ADD COLUMN NO_DEPARTAMENTO text;

ALTER TABLE webapp.TB_USUARIO
    ADD CONSTRAINT CC_TB_USUARIO_NO_FUNCAO_CARGO_01
        CHECK (char_length(NO_FUNCAO_CARGO) BETWEEN 1 AND 200),
    ADD CONSTRAINT CC_TB_USUARIO_NO_DEPARTAMENTO_01
        CHECK (char_length(NO_DEPARTAMENTO) BETWEEN 1 AND 200);

CREATE TABLE webapp.TB_PAPEL (
    ID_PAPEL bigint GENERATED ALWAYS AS IDENTITY,
    NO_PAPEL text NOT NULL,
    CONSTRAINT PK_TB_PAPEL PRIMARY KEY (ID_PAPEL),
    CONSTRAINT CC_TB_PAPEL_NO_PAPEL_01 CHECK (
        char_length(NO_PAPEL) BETWEEN 1 AND 200
    )
);

CREATE UNIQUE INDEX IX_TB_PAPEL_01 ON webapp.TB_PAPEL (lower(NO_PAPEL));

CREATE TABLE webapp.TB_USUARIO_PAPEL (
    ID_USUARIO bigint NOT NULL,
    ID_PAPEL bigint NOT NULL,
    CONSTRAINT PK_TB_USUARIO_PAPEL PRIMARY KEY (ID_USUARIO, ID_PAPEL),
    CONSTRAINT FK_TB_USUARIO_PAPEL_TB_USUARIO FOREIGN KEY (ID_USUARIO)
        REFERENCES webapp.TB_USUARIO (ID_USUARIO)
        ON DELETE CASCADE,
    CONSTRAINT FK_TB_USUARIO_PAPEL_TB_PAPEL FOREIGN KEY (ID_PAPEL)
        REFERENCES webapp.TB_PAPEL (ID_PAPEL)
);

CREATE INDEX IX_TB_USUARIO_PAPEL_01
    ON webapp.TB_USUARIO_PAPEL (ID_PAPEL, ID_USUARIO);

COMMENT ON COLUMN webapp.TB_USUARIO.NO_FUNCAO_CARGO IS
    'Função ou cargo ocupado pelo usuário, texto livre de 1 a 200 caracteres; '
    'nulo quando não informado.';
COMMENT ON COLUMN webapp.TB_USUARIO.NO_DEPARTAMENTO IS
    'Departamento ao qual o usuário pertence, texto livre de 1 a 200 caracteres; '
    'nulo quando não informado.';

COMMENT ON TABLE webapp.TB_PAPEL IS
    'Cadastro de papéis disponíveis para autorização; cada linha representa '
    'um papel reutilizável por diferentes usuários.';
COMMENT ON COLUMN webapp.TB_PAPEL.ID_PAPEL IS
    'Chave primária - tb_papel. Identificador interno gerado pelo banco, '
    'sem significado de negócio.';
COMMENT ON COLUMN webapp.TB_PAPEL.NO_PAPEL IS
    'Nome de exibição do papel, obrigatório, com 1 a 200 caracteres e único '
    'sem diferenciar maiúsculas e minúsculas.';
COMMENT ON INDEX webapp.IX_TB_PAPEL_01 IS
    'Garante unicidade do nome do papel sem diferenciar maiúsculas e minúsculas.';

COMMENT ON TABLE webapp.TB_USUARIO_PAPEL IS
    'Associação entre usuários e papéis; cada linha atribui um papel a um usuário. '
    'A associação é removida quando o usuário é excluído e o papel não é excluído '
    'automaticamente enquanto houver associações.';
COMMENT ON COLUMN webapp.TB_USUARIO_PAPEL.ID_USUARIO IS
    'Chave estrangeira - tb_usuario.id_usuario. Usuário que recebe o papel; '
    'compõe a chave primária da associação.';
COMMENT ON COLUMN webapp.TB_USUARIO_PAPEL.ID_PAPEL IS
    'Chave estrangeira - tb_papel.id_papel. Papel atribuído ao usuário; '
    'compõe a chave primária da associação.';
COMMENT ON CONSTRAINT FK_TB_USUARIO_PAPEL_TB_USUARIO
    ON webapp.TB_USUARIO_PAPEL IS
    'Vínculo com o usuário; exclui somente suas associações quando o usuário é removido.';
COMMENT ON CONSTRAINT FK_TB_USUARIO_PAPEL_TB_PAPEL
    ON webapp.TB_USUARIO_PAPEL IS
    'Vínculo com o papel; impede sua exclusão enquanto estiver atribuído.';
COMMENT ON INDEX webapp.IX_TB_USUARIO_PAPEL_01 IS
    'Suporta a busca de usuários atribuídos a um papel.';

GRANT SELECT ON webapp.TB_PAPEL TO webapp_api;
GRANT SELECT, INSERT, DELETE ON webapp.TB_USUARIO_PAPEL TO webapp_api;

COMMIT;
