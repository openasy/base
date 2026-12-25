ARG BASE
FROM openasy-test/base-build AS build
ARG DATA_OWNER
COPY . .
RUN DATA_OWNER=$DATA_OWNER openasy-build
FROM openasy-test/$BASE
ARG DATA_OWNER
COPY --from=build /out /
VOLUME /data
USER $DATA_OWNER
CMD ["server/main.ts"]
