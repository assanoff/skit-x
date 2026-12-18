# The image of skit-x in the stand: the binary that build.run of
# .stend/stend.yaml makes on the host (go.mod replaces github.com/assanoff/skit
# with ../skit, outside the build context). The migrations are in the binary.
# alpine has the sh, nc and wget of the command and the healthcheck of app in
# .stend/compose.yml.
FROM alpine:3.24
RUN apk add --no-cache ca-certificates tzdata
COPY bin/skit-x /usr/bin/skit-x
EXPOSE 8080 8081 9090 6060
CMD ["/usr/bin/skit-x", "serve"]
