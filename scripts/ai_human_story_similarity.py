from sfi import Data
import openai
import numpy as np
from scipy.spatial.distance import cosine
import random


random.seed(1234)
openai.api_key = 'XXX'

def get_embedding(text, model="text-embedding-ada-002"):
    """
    Fetch the embedding of a text using the specified model

    Args:
    text (str): Text to get the embedding for
    model (str): Name of the model to use

    Returns:
    np.array: Embedding of the text
    """
    text = text.replace("\n", " ")
    return openai.Embedding.create(input=[text], model=model)['data'][0]['embedding']

stories = np.array(Data.get("writer_story_for_python"))
ai_ideas = np.array(Data.get("ai_idea_combined0"))
conditions = np.array(Data.get("condition"))

story_embeddings = []

for row_idx, story in enumerate(stories):
    idea = ai_ideas[row_idx]
    if story:
        story_embedding = get_embedding(story)
        story_embeddings.append(story_embedding)
        # Data.storeAt("embeddings", row_idx, story_embedding)
    else:
        story_embeddings.append([])
    if not idea or not story:
        continue
    idea_embedding = get_embedding(idea)
    sim_idea_score = 1 - cosine(story_embedding, idea_embedding)
    Data.storeAt("sim_idea", row_idx, sim_idea_score)

for idx, story in enumerate(stories):
    story_embedding = story_embeddings[idx]
    if story:
        embeddings_allbuti = [item for item in story_embeddings if item != story_embedding and item != []]
        average_allbuti = np.mean(embeddings_allbuti, axis=0)
        sim_allstories_score = 1 - cosine(story_embedding, average_allbuti)
        Data.storeAt("sim_allstories", idx, sim_allstories_score)

        condidx = conditions[idx]
        embeddings_allbutcondi = [embed for embed, cond in zip(story_embeddings, conditions) if cond == condidx]
        embeddings_allbutcondi = [item for item in embeddings_allbutcondi if item != []]
        average_allbutcondi = np.mean(embeddings_allbutcondi, axis=0)
        sim_cstories_score = 1 - cosine(story_embedding, average_allbutcondi)
        Data.storeAt("sim_cstories", idx, sim_cstories_score)

