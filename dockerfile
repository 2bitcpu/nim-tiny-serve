FROM arm64v8/nim:latest AS builder

RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends locales \
    libclang-dev \
    binaryen \
    musl-tools \
    ; \
    echo "en_US.UTF-8 UTF-8" >> /etc/locale.gen; \
    locale-gen; \
    echo "deb http://deb.debian.org/debian bookworm-backports main" > /etc/apt/sources.list.d/backports.list; \
    apt-get update; \
    apt-get install -y --no-install-recommends -t bookworm-backports upx-ucl; \
    rm -rf /var/lib/apt/lists/*;

WORKDIR /usr/src/app

COPY *.nimble ./
RUN nimble install -y --depsOnly

COPY . .

RUN nim c \
    --gcc.exe:musl-gcc \
    --gcc.linkerexe:musl-gcc \
    -d:release \
    -d:useMalloc \
    --opt:size \
    --mm:arc \
    --stackTrace:off \
    --lineTrace:off \
    --passC:"-flto -ffunction-sections -fdata-sections" \
    --passL:"-flto -s -static -Wl,--gc-sections -Wl,--build-id=none" \
    --out:build/musl/tiny-serve \
    src/main.nim

RUN strip --strip-all \
    --remove-section=.comment \
    --remove-section=.note \
    --remove-section=.note.ABI-tag \
    --remove-section=.note.gnu.build-id \
    build/musl/tiny-serve \
    && upx --best --lzma build/musl/tiny-serve

RUN mkdir -p /html/img
RUN mkdir -p /html/css

FROM scratch

COPY --from=builder /usr/src/app/build/musl/tiny-serve /tiny-serve
COPY --from=builder /html /html
COPY ./html/* /html/

EXPOSE 3060

ENTRYPOINT ["/tiny-serve"]
