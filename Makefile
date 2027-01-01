# $NetBSD$

PKGNAME=	llama-models-0.1
CATEGORIES=	mate
PKGREVISION=	2

MAINTAINER=	pkgsrc-users@NetBSD.org
HOMEPAGE=	https://huggingface.co/Qwen/Qwen3-32B-GGUF
COMMENT=	Download script for GGUF models (Qwen3, Gemma 4, GLM) for llama.cpp
LICENSE=	apache-2.0

DEPENDS+=	llama>=0.0:../../mate/llama

NO_BUILD=		yes
NO_CONFIGURE=		yes
NO_CHECKSUM=		yes
WRKSRC=			${WRKDIR}

FILESDIR=		${.CURDIR}/files

INSTALLATION_DIRS+=	bin
INSTALLATION_DIRS+=	share/llama/models

SUBST_CLASSES+=		paths
SUBST_STAGE.paths=	pre-install
SUBST_FILES.paths=	llama-fetch-models
SUBST_SED.paths=	-e 's,@PREFIX@,${PREFIX},g'

do-extract:
	${MKDIR} ${WRKSRC}
	${CP} ${FILESDIR}/llama-fetch-models.sh ${WRKSRC}/llama-fetch-models

do-install:
	${INSTALL_SCRIPT} ${WRKSRC}/llama-fetch-models \
		${DESTDIR}${PREFIX}/bin/llama-fetch-models

.include "../../mk/bsd.pkg.mk"
