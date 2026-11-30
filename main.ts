import { requestAzureClientCredentialsToken } from "@navikt/oasis";
import { createClient as createSanityClient } from "@sanity/client";
import createClient from "openapi-fetch";
import type { paths } from "./openapi/behandling-typer.ts";

const dataset = process.env.SANITY_DATASET || "development";
const token = process.env.SANITY_TOKEN || "";

const sanityClient = createSanityClient({
  projectId: "rt6o382n",
  dataset,
  token,
  useCdn: false,
  apiVersion: "2021-10-01",
});

const behandlingClient = createClient<paths>({
  baseUrl: process.env.DP_BEHANDLING_URL,
});

async function hentOpplysninger() {
  const audience = process.env.DP_BEHANDLING_AUDIENCE;
  if (!audience) {
    throw new Error("DP_BEHANDLING_AUDIENCE is not set");
  }
  console.log("Henter clientCredentials for audience:", audience);
  const clientCredentials = await requestAzureClientCredentialsToken(audience);
  if (!clientCredentials.ok) {
    throw new Error(
      `Failed to get client credentials token: ${clientCredentials.error.message}`
    );
  }

  const onBehalfOfToken = clientCredentials.token;

  console.log("Henter opplysningstyper fra dp-behandling");
  const { data, response } = await behandlingClient.GET("/opplysningstyper", {
    headers: {
      "Content-Type": "application/json",
      Accept: "application/json",
      Authorization: `Bearer ${onBehalfOfToken}`,
      connection: "keep-alive",
    },
  });

  if (data) {
    return data;
  }

  throw new Error(
    `Uhåndtert feil i hentOpplysninger(). ${response.status} - ${response.statusText}`
  );
}

async function syncOpplysninger() {
  const opplysninger = await hentOpplysninger();

  console.log(`Henta ${opplysninger.length} opplysninger fra dp-behandling`);

  const dokumenter = await sanityClient.fetch(
    '*[_type == "regelmotorOpplysning"]{opplysningTypeId, _id}'
  );

  console.log(
    `Henta ${dokumenter.length} eksisterende regelmotorOpplysninger fra Sanity`
  );

  const transaction = sanityClient.transaction();

  for (const opplysning of opplysninger) {
    const eksisterendeDokument = dokumenter.find(
      (doc: { opplysningTypeId: string; _id: string }) =>
        doc.opplysningTypeId === opplysning.opplysningTypeId
    );

    if (eksisterendeDokument) {
      transaction.patch(eksisterendeDokument._id, {
        set: {
          navn: opplysning.navn,
          datatype: opplysning.datatype,
        },
      });
    } else {
      transaction.create({
        _type: "regelmotorOpplysning",
        opplysningTypeId: opplysning.opplysningTypeId,
        navn: opplysning.navn,
        datatype: opplysning.datatype,
      });
    }
  }

  const dryRun = process.env.DRY_RUN === "true";
  if (!dryRun) {
    await transaction.commit();
    console.info(`Ferdig! Synka ${opplysninger.length} opplysninger`);
  } else {
    console.info(`Dry run: Ville synka ${opplysninger.length} opplysninger`);
  }
}

syncOpplysninger();
